using System.IO.Compression;
using GrillFlow.Offline;
using Microsoft.Data.Sqlite;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class BackupTests : IDisposable
{
    private readonly string _root = Directory.CreateTempSubdirectory("grill-backup-test-").FullName;

    private string File_(string name) => Path.Combine(_root, name);

    private string Folder => File_("backups");

    private BackupContext Context(string org = "braga") => new(
        org,
        "1.0.0",
        "device-1234",
        new Dictionary<string, string> { ["printer.json"] = File_("printer.json") });

    public void Dispose()
    {
        SqliteConnection.ClearAllPools();
        try { Directory.Delete(_root, recursive: true); } catch { }
    }

    [Fact]
    public void Restore_OnEmptyDatabase_HoldsPendingForReview()
    {
        File.WriteAllText(File_("printer.json"), "{\"TcpPort\":9100}");
        string zip;
        using (var source = new LocalDatabase(File_("a.db")))
        {
            source.EnqueueMutation("grill:openTable", "{}", "m1");
            source.SetCache("last_pull", "{}");
            zip = new BackupService(source).Create(Folder, BackupKind.Manual, Context());
        }
        File.WriteAllText(File_("printer.json"), "{\"TcpPort\":1}");

        using var target = new LocalDatabase(File_("b.db"));
        var result = new BackupService(target).Restore(zip, Folder, Context());

        Assert.Equal(1, result.Data.HeldForReview);
        Assert.Equal(0, target.CountPending());
        Assert.Equal(1, target.CountFailed());
        Assert.Equal("{}", target.GetCache("last_pull"));
        Assert.Equal("{\"TcpPort\":9100}", File.ReadAllText(File_("printer.json")));
        Assert.True(File.Exists(result.SafetyBackupPath));
    }

    [Fact]
    public void Restore_KeepsCurrentQueue_AndDoesNotDuplicate()
    {
        using var db = new LocalDatabase(File_("a.db"));
        var backup = new BackupService(db);
        db.EnqueueMutation("grill:openTable", "{}", "m1");
        var zip = backup.Create(Folder, BackupKind.Manual, Context());

        db.MarkMutation("m1", "applied");
        db.EnqueueMutation("grill:requestBill", "{}", "m2");
        backup.Restore(zip, Folder, Context());
        var again = backup.Restore(zip, Folder, Context());

        Assert.Equal(0, again.Data.HeldForReview);
        Assert.Equal(0, again.Data.HistoryImported);
        Assert.Equal("m2", Assert.Single(db.GetPendingMutations()).ClientMutationId);
        Assert.Equal(0, db.CountFailed());
    }

    [Fact]
    public void Restore_RejectsOtherStore()
    {
        using var db = new LocalDatabase(File_("a.db"));
        var backup = new BackupService(db);
        var zip = backup.Create(Folder, BackupKind.Manual, Context("outra"));

        Assert.Throws<BackupException>(() => backup.Restore(zip, Folder, Context()));
    }

    [Fact]
    public void Inspect_RejectsTamperedBackup()
    {
        using var db = new LocalDatabase(File_("a.db"));
        var backup = new BackupService(db);
        var zip = backup.Create(Folder, BackupKind.Manual, Context());
        using (var archive = ZipFile.Open(zip, ZipArchiveMode.Update))
        {
            archive.GetEntry("grillflow.db")!.Delete();
            using var writer = new StreamWriter(archive.CreateEntry("grillflow.db").Open());
            writer.Write("outro conteúdo");
        }

        Assert.Throws<BackupException>(() => backup.Inspect(zip, "braga"));
    }

    [Fact]
    public void Create_PrunesOldAutomatic_ButKeepsManual()
    {
        using var db = new LocalDatabase(File_("a.db"));
        var backup = new BackupService(db);
        var manual = backup.Create(Folder, BackupKind.Manual, Context());
        for (var i = 0; i < BackupService.KeepAutomatic + 3; i++)
            backup.Create(Folder, BackupKind.Automatic, Context());

        Assert.Equal(BackupService.KeepAutomatic, Directory.GetFiles(Folder, "*-auto-*.zip").Length);
        Assert.True(File.Exists(manual));
    }

    [Fact]
    public void CorruptDatabase_IsSetAside_NotDeleted()
    {
        var path = File_("a.db");
        File.WriteAllText(path, new string('x', 4096));

        using var db = new LocalDatabase(path);

        Assert.NotNull(db.QuarantinedPath);
        Assert.True(File.Exists(db.QuarantinedPath));
        Assert.Equal(0, db.CountPending());
    }
}
