namespace GrillFlow.Core.Config;

public sealed class ApiOptions
{
    public const string SectionName = "Api";
    public string BaseUrl { get; set; } = "https://api.fgaos.com.br";
    public string Flavor { get; set; } = "grillflow";
    public string OrgSlug { get; set; } = "";
}

public sealed class OfflineOptions
{
    public const string SectionName = "Offline";
    public string DatabasePath { get; set; } = "grillflow-local.db";
    public string DeviceId { get; set; } = "";
}

public sealed class AppUpdateOptions
{
    public const string SectionName = "Update";
    public bool Enabled { get; set; } = true;
    public string FeedUrl { get; set; } = "";
}
