using System.Collections.ObjectModel;
using CommunityToolkit.Mvvm.ComponentModel;
using GrillFlow.Core.Models;

namespace GrillFlow.App.ViewModels;

/// <summary>Linha da lista de categorias (categoria ou subcategoria) com edição direto na linha.</summary>
public sealed partial class CategoryRowViewModel : ObservableObject
{
    public const string DefaultColor = "#757575";

    /// <summary>Paleta do seletor de cor (tons parecidos com os da referência).</summary>
    public static IReadOnlyList<string> PaletteColors { get; } =
    [
        "#1976D2", "#0288D1", "#00ACC1", "#26A69A", "#43A047", "#9CCC65", "#FDD835", "#FFB300",
        "#FB8C00", "#E53935", "#D81B60", "#8E24AA", "#5E35B1", "#795548", "#757575", "#37474F",
    ];

    private readonly Action<CategoryRowViewModel> _edited;

    public CategoryRowViewModel(FinanceCategory model, IReadOnlyList<FilterOption> dreGroups,
        CategoryRowViewModel? parent, bool isExpanded, Action<CategoryRowViewModel> edited)
    {
        Model = model;
        Parent = parent;
        DreGroups = dreGroups;
        _edited = edited;
        // Campos direto (não as propriedades) para a montagem inicial não disparar gravação.
        name = model.Name;
        color = string.IsNullOrWhiteSpace(model.Color) ? DefaultColor : model.Color!;
        this.isExpanded = isExpanded;
        selectedDreGroup = dreGroups.FirstOrDefault(g => g.Value == (model.DreGroup ?? "")) ?? dreGroups[0];
    }

    public FinanceCategory Model { get; }
    public CategoryRowViewModel? Parent { get; }
    public IReadOnlyList<FilterOption> DreGroups { get; }
    public ObservableCollection<CategoryRowViewModel> Children { get; } = new();

    public string Id => Model.Id;
    public bool IsExpense => Model.IsExpense;
    public bool IsSubcategory => Parent != null;
    public bool HasChildren => Children.Count > 0;
    /// <summary>Só categorias de despesa de 1º nível escolhem o grupo do DRE (subcategorias herdam).</summary>
    public bool ShowDreGroup => IsExpense && !IsSubcategory;
    public string DreGroupValue => SelectedDreGroup?.Value ?? "";

    /// <summary>Marca a linha recém-criada: a tela foca o nome para já digitar.</summary>
    public bool IsNew { get; set; }

    [ObservableProperty] private string name;
    [ObservableProperty] private string color;
    [ObservableProperty] private bool isExpanded;
    [ObservableProperty] private bool isPaletteOpen;
    [ObservableProperty] private FilterOption? selectedDreGroup;

    partial void OnNameChanged(string value)
    {
        if (value.Trim() != Model.Name) _edited(this);
    }

    partial void OnColorChanged(string value)
    {
        IsPaletteOpen = false;
        if (!string.Equals(value, Model.Color ?? DefaultColor, StringComparison.OrdinalIgnoreCase)) _edited(this);
    }

    partial void OnSelectedDreGroupChanged(FilterOption? value)
    {
        if ((value?.Value ?? "") != (Model.DreGroup ?? "")) _edited(this);
    }
}
