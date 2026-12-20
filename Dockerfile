# ---- Stage 1: build ----
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

COPY src/JobFit.Api/JobFit.Api.csproj src/JobFit.Api/
RUN dotnet restore src/JobFit.Api/JobFit.Api.csproj

COPY src/JobFit.Api/ src/JobFit.Api/
RUN dotnet publish src/JobFit.Api/JobFit.Api.csproj -c Release -o /app/publish --no-restore

# ---- Stage 2: run ----
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app

COPY --from=build /app/publish .

USER $APP_UID
EXPOSE 8080
ENTRYPOINT ["dotnet", "JobFit.Api.dll"]
