
using System.Diagnostics;
using System.Text.RegularExpressions;
using Npgsql;

var builder = WebApplication.CreateBuilder(args);

// Configure JSON console logging
builder.Logging.AddJsonConsole();

// Read PostgreSQL connection string
var connectionString = builder.Configuration.GetConnectionString("Postgres")
    ?? throw new InvalidOperationException(
        "ConnectionStrings:Postgres is required");

// Register PostgreSQL data source
builder.Services.AddNpgsqlDataSource(connectionString);

// Register health checks
builder.Services.AddHealthChecks();

var app = builder.Build();

// --------------------------------------------------
// Liveness probe
// Kubernetes should not depend on database availability.
// --------------------------------------------------
app.MapGet("/health/live", () =>
{
    return Results.Ok(new { status = "live" });
});

// --------------------------------------------------
// Readiness probe
// Checks whether the application can connect to PostgreSQL.
// --------------------------------------------------
app.MapGet("/health/ready", async (
    NpgsqlDataSource db,
    CancellationToken ct) =>
{
    try
    {
        await using var cmd = db.CreateCommand("SELECT 1");
        await cmd.ExecuteScalarAsync(ct);

        return Results.Ok(new { status = "ready" });
    }
    catch (Exception ex)
    {
        app.Logger.LogWarning(
            ex,
            "Readiness check failed");

        return Results.StatusCode(503);
    }
});

// --------------------------------------------------
// HTTP Request Logging Middleware
// --------------------------------------------------
app.Use(async (ctx, next) =>
{
    var sw = Stopwatch.StartNew();

    await next();

    app.Logger.LogInformation(
        "HTTP {Method} {Path} {Status} {ElapsedMs}ms TraceId={TraceId}",
        ctx.Request.Method,
        ctx.Request.Path,
        ctx.Response.StatusCode,
        sw.ElapsedMilliseconds,
        ctx.TraceIdentifier);
});

// --------------------------------------------------
// GET API - Retrieve latest 50 greetings
// --------------------------------------------------
app.MapGet("/api/greetings", async (
    NpgsqlDataSource db,
    CancellationToken ct) =>
{
    var result = new List<Greeting>();

    await using var cmd = db.CreateCommand(
        """
        SELECT id, name, message, created_at
        FROM greetings
        ORDER BY id DESC
        LIMIT 50
        """);

    await using var reader = await cmd.ExecuteReaderAsync(ct);

    while (await reader.ReadAsync(ct))
    {
        result.Add(
            new Greeting(
                reader.GetInt64(0),
                reader.GetString(1),
                reader.GetString(2),
                reader.GetDateTime(3)));
    }

    return Results.Ok(result);
});

// --------------------------------------------------
// POST API - Create a new greeting
// --------------------------------------------------
app.MapPost("/api/greetings", async (
    CreateGreeting input,
    NpgsqlDataSource db,
    CancellationToken ct) =>
{
    var name = input.Name?.Trim();

    // Validate input
    if (string.IsNullOrWhiteSpace(name) ||
        name.Length > 60 ||
        !Regex.IsMatch(name, @"^[\p{L}\p{N} .'-]+$"))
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

    // Insert greeting into PostgreSQL
    await using var cmd = db.CreateCommand(
        """
        INSERT INTO greetings (name, message)
        VALUES ($1, $2)
        RETURNING id, created_at
        """);

    cmd.Parameters.AddWithValue(name);
    cmd.Parameters.AddWithValue(
        $"Hello, {name}! Welcome to AKS.");

    await using var reader = await cmd.ExecuteReaderAsync(ct);

    await reader.ReadAsync(ct);

    var id = reader.GetInt64(0);
    var createdAt = reader.GetDateTime(1);

    var greeting = new Greeting(
        id,
        name,
        $"Hello, {name}! Welcome to AKS.",
        createdAt);

    return Results.Created(
        $"/api/greetings/{id}",
        greeting);
});

// Start application
app.Run();

// --------------------------------------------------
// Request and Response Models
// --------------------------------------------------
record CreateGreeting(string? Name);

record Greeting(
    long Id,
    string Name,
    string Message,
    DateTime CreatedAt);
