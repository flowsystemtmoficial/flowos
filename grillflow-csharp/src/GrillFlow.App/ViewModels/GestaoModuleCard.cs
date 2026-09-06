namespace GrillFlow.App.ViewModels;

public sealed class GestaoModuleCard
{
    public required string Key { get; init; }
    public required string Eyebrow { get; init; }
    public required string Title { get; init; }
    public required string Subtitle { get; init; }
    public required string AccentHex { get; init; }
    public string Icon { get; init; } = "•";
    /// <summary>Caminho da imagem de capa embutida (Resource).</summary>
    public string? CoverImage { get; init; }
}
