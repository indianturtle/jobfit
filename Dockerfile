# ---- Stage 1: build the API ----
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

COPY src/JobFit.Api/JobFit.Api.csproj src/JobFit.Api/
RUN dotnet restore src/JobFit.Api/JobFit.Api.csproj

COPY src/JobFit.Api/ src/JobFit.Api/
RUN dotnet publish src/JobFit.Api/JobFit.Api.csproj -c Release -o /app/publish --no-restore

# ---- Stage 2: build the migration runner ----
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build-migrations
WORKDIR /src

COPY src/JobFit.Migrations/JobFit.Migrations.csproj src/JobFit.Migrations/
RUN dotnet restore src/JobFit.Migrations/JobFit.Migrations.csproj

COPY src/JobFit.Migrations/ src/JobFit.Migrations/
RUN dotnet publish src/JobFit.Migrations/JobFit.Migrations.csproj -c Release -o /app/publish --no-restore

# ---- Stage 3: run the migrations ----
FROM mcr.microsoft.com/dotnet/runtime:10.0 AS migrate
WORKDIR /app

COPY --from=build-migrations /app/publish .
COPY db/migrations/ db/migrations/

USER $APP_UID
ENTRYPOINT ["dotnet", "JobFit.Migrations.dll"]

# ---- Stage 4: run the API (last, so it is the default target) ----
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app

COPY --from=build /app/publish .

USER $APP_UID
EXPOSE 8080
ENTRYPOINT ["dotnet", "JobFit.Api.dll"]
