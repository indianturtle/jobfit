using Npgsql;

var connectionString = Environment.GetEnvironmentVariable("ConnectionStrings__Default");
if (string.IsNullOrWhiteSpace(connectionString))
{
    Console.Error.WriteLine("ConnectionStrings__Default is not set.");
    return 1;
}

try
{
    await using var dataSource = NpgsqlDataSource.Create(connectionString);

    await using var createTable = dataSource.CreateCommand("""
        CREATE TABLE IF NOT EXISTS schema_migrations (
            version     text        PRIMARY KEY,
            applied_at  timestamptz NOT NULL DEFAULT now()
        )
        """);
    await createTable.ExecuteNonQueryAsync();

    var applied = new HashSet<string>();
    await using var selectApplied = dataSource.CreateCommand("SELECT version FROM schema_migrations");
    await using (var reader = await selectApplied.ExecuteReaderAsync())
    {
        while (await reader.ReadAsync())
        {
            applied.Add(reader.GetString(0));
        }
    }

    var migrationsPath = args.Length > 0 ? args[0] : "db/migrations";
    var pending = Directory.GetFiles(migrationsPath, "*.sql")
        .Where(file => !applied.Contains(Path.GetFileName(file)))
        .OrderBy(file => Path.GetFileName(file), StringComparer.Ordinal)
        .ToList();

    Console.WriteLine($"{applied.Count} already applied, {pending.Count} pending.");

    var isDsql = Environment.GetEnvironmentVariable("DATABASE_ENGINE") == "dsql";
    foreach (var file in pending)
    {
        var version = Path.GetFileName(file);
        var sql = await File.ReadAllTextAsync(file);
        if (!isDsql)
        {
            // CREATE INDEX ASYNC exists only in Aurora DSQL.
            sql = sql.Replace(" INDEX ASYNC ", " INDEX ");
        }

        // Two separate transactions: DSQL doesn't allow DDL and data changes in the same one.
        await using var applyMigration = dataSource.CreateCommand(sql);
        await applyMigration.ExecuteNonQueryAsync();

        await using var recordMigration = dataSource.CreateCommand("INSERT INTO schema_migrations (version) VALUES ($1)");
        recordMigration.Parameters.AddWithValue(version);
        await recordMigration.ExecuteNonQueryAsync();

        Console.WriteLine($"Applied: {version}");
    }

    return 0;
}
catch (Exception ex)
{
    // An unhandled exception can hang instead of exiting when this is a container's main process.
    Console.Error.WriteLine($"Migration failed: {ex}");
    return 1;
}
