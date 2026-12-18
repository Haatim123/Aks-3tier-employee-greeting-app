FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build 
WORKDIR /src 
COPY EmployeeGreeting.Api.csproj ./
RUN dotnet restore
COPY . ./
RUN dotnet publish -c Release -o /out --no-restore /p:UseAppHost=false
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS runtime
WORKDIR /app 
COPY --from=build /out .
USER $APP_UID
ENV ASNETCORE_HTTP_PORTS=8080
EXPOSE 8080 
ENTRYPOINT ["dotnet", "EmployeeGreeting.Api.dll"]