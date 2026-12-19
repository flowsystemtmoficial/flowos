using CommunityToolkit.Mvvm.ComponentModel;

namespace GrillFlow.App.ViewModels;

public sealed class ModuleCard
{
    public required string Key { get; init; }
    public required string Title { get; init; }
    public required string Subtitle { get; init; }
    public required string Accent { get; init; }
    public string Icon { get; init; } = "•";
    public string? Shortcut { get; init; }
    public bool IsPrimary { get; init; }
}

public sealed partial class NavItem : ObservableObject
{
    public required string Key { get; init; }
    public required string Label { get; init; }
    public string Icon { get; init; } = "•";

    /// <summary>URI de imagem (pack://) que substitui o glifo quando informada.</summary>
    public string? IconImage { get; init; }

    [ObservableProperty]
    private bool isActive;

    [ObservableProperty]
    private string? badgeText;

    [ObservableProperty]
    private bool hasBadge;
}

/// <summary>Grupo da gaveta lateral (ex.: "Produtos", "Opções da loja"), recolhível.</summary>
public sealed partial class NavGroup : ObservableObject
{
    public required string Title { get; init; }
    public string Icon { get; init; } = "•";
    public List<NavItem> Items { get; init; } = [];

    [ObservableProperty]
    private bool isExpanded = true;

    [CommunityToolkit.Mvvm.Input.RelayCommand]
    private void ToggleExpanded() => IsExpanded = !IsExpanded;
}

public sealed class CategorySlice
{
    public required string Name { get; init; }
    public decimal Amount { get; init; }
    public string AmountText { get; init; } = "";
    public string PercentText { get; init; } = "";
    public required string ColorHex { get; init; }
}

public sealed class RankRowVm
{
    public int Rank { get; init; }
    public string RankLabel => $"#{Rank}";
    public required string Title { get; init; }
    public required string Subtitle { get; init; }
    public required string ValueText { get; init; }
    public double BarRatio { get; init; }
    public string AccentHex { get; init; } = "#FFFF4500";
}
