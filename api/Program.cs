
using System.Diagnostics;
using System.Text.RegularExpressions;
using Npgsql;

var builder = WebApplication.CreateBuilder(args);

builder.Logging.AddJsonConsole();

// --------------------------------------------------
// Database Configuration
// Non-sensitive database settings
// --------------------------------------------------

var databaseHost =
    builder.Configuration["Database:Host"] ?? "postgres";

var databaseName =
    builder.Configuration["Database:Name"] ?? "employeedb";

var databaseUser =
    builder.Configuration["Database:User"] ?? "employee";

// Azure Key Vault CSI-mounted secret file
var passwordFile =
    builder.Configuration["Database:PasswordFile"]
    ?? "/mnt/secrets/db-password";

// Read database password from the mounted secret file
var databasePassword =
    File.ReadAllText(passwordFile).TrimEnd('\r', '\n');

// --------------------------------------------------
// PostgreSQL Connection String
// --------------------------------------------------

var connectionStringBuilder = new NpgsqlConnectionStringBuilder
{
    Host = databaseHost,
    Port = 5432,
    Database = databaseName,
    Username = databaseUser,
    Password = databasePassword,
    Pooling = true,
    SslMode = SslMode.Prefer
};

var connectionString = connectionStringBuilder.ConnectionString;

// Register PostgreSQL data source
builder.Services.AddNpgsqlDataSource(connectionString);

// Build application
var app = builder.Build();

// --------------------------------------------------
// Liveness Probe
// Does not depend on database availability
// --------------------------------------------------

app.MapGet("/health/live", () =>
{
    return Results.Ok(new
    {
        status = "live"
    });
});

// --------------------------------------------------
// Readiness Probe
// Checks PostgreSQL connectivity
// --------------------------------------------------

app.MapGet("/health/ready", async (
    NpgsqlDataSource db,
    CancellationToken ct) =>
{
    try
    {
        await using var command = db.CreateCommand("SELECT 1");

        await command.ExecuteScalarAsync(ct);

        return Results.Ok(new
        {
            status = "ready"
        });
    }
    catch (Exception ex)
    {
        app.Logger.LogWarning(
            ex,
            "Database readiness check failed");

        return Results.StatusCode(503);
    }
});

// --------------------------------------------------
// HTTP Request Logging Middleware
// --------------------------------------------------

app.Use(async (context, next) =>
{
    var stopwatch = Stopwatch.StartNew();

    try
    {
        await next();
    }
    finally
    {
        app.Logger.LogInformation(
            "HTTP {Method} {Path} {Status} {ElapsedMs}ms",
            context.Request.Method,
            context.Request.Path,
            context.Response.StatusCode,
            stopwatch.ElapsedMilliseconds);
    }
});

// --------------------------------------------------
// GET API - Retrieve Latest 50 Greetings
// --------------------------------------------------

app.MapGet("/api/greetings", async (
    NpgsqlDataSource db,
    CancellationToken ct) =>
{
    var greetings = new List<Greeting>();

    await using var command = db.CreateCommand(
        """
        SELECT id, name, message, created_at
        FROM greetings
        ORDER BY id DESC
        LIMIT 50
        """);

    await using var reader =
        await command.ExecuteReaderAsync(ct);

    while (await reader.ReadAsync(ct))
    {
        greetings.Add(new Greeting(
            reader.GetInt64(0),
            reader.GetString(1),
            reader.GetString(2),
            reader.GetDateTime(3)));
    }

    return Results.Ok(greetings);
});

// --------------------------------------------------
// POST API - Create a New Greeting
// --------------------------------------------------

app.MapPost("/api/greetings", async (
    CreateGreeting input,
    NpgsqlDataSource db,
    CancellationToken ct) =>
{
    var name = input.Name?.Trim();

    // Validate input
    if (
        string.IsNullOrWhiteSpace(name) ||
        name.Length > 60 ||
        !Regex.IsMatch(name, @"^[\p{L}\p{N} .'-]+$")
    )
    {
        return Results.ValidationProblem(
            new Dictionary<string, string[]>
            {
                ["name"] =
                [
                    "Enter a name (1-60 characters; letters, numbers, spaces, periods, apostrophes, and hyphens only)."
                ]
            });
    }

    var message = $"Hello, {name}! Welcome to AKS.";

    // Insert greeting into PostgreSQL
    await using var command = db.CreateCommand(
        """
        INSERT INTO greetings (name, message)
        VALUES ($1, $2)
        RETURNING id, created_at
        """);

    command.Parameters.AddWithValue(name);
    command.Parameters.AddWithValue(message);

    await using var reader =
        await command.ExecuteReaderAsync(ct);

    await reader.ReadAsync(ct);

    var greeting = new Greeting(
        reader.GetInt64(0),
        name,
        message,
        reader.GetDateTime(1));

    return Results.Created(
        $"/api/greetings/{greeting.Id}",
        greeting);
});

// --------------------------------------------------
// Start Application
// --------------------------------------------------

app.Run();

// --------------------------------------------------
// Request and Response Models
// --------------------------------------------------

record CreateGreeting(string? Name);

record Greeting(
    long Id,
    string Name,
    string Message,
    DateTime CreatedAt
);
