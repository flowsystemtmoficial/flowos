using System.Collections.ObjectModel;
using System.Windows;
using System.Windows.Threading;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.Converters;
using GrillFlow.App.Services;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Mesas: cardápio lateral (categorias, busca e quantidade).</summary>
public sealed partial class MesasViewModel
{
    private void ApplyMenuItems(IEnumerable<MenuItem> menu)
    {
        Menu.Clear();
        foreach (var m in menu.Where(i => i.Ativo))
        {
            m.ImagemUrl = BrandingService.NormalizeMediaUrl(m.ImagemUrl);
            Menu.Add(m);
        }

        var cats = Menu
            .Select(m => m.Categoria?.Trim())
            .Where(c => !string.IsNullOrWhiteSpace(c))
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .OrderBy(c => c, StringComparer.OrdinalIgnoreCase)
            .ToList();

        Categories.Clear();
        Categories.Add("Todos");
        foreach (var c in cats!)
            Categories.Add(c!);

        if (!Categories.Contains(SelectedCategory, StringComparer.OrdinalIgnoreCase))
            SelectedCategory = "Todos";

        _menuLoaded = true;
        ApplyMenuFilter();
        _ = UrlToImageConverter.PrefetchManyAsync(Menu.Select(m => m.ImagemUrl), 128);
    }

    partial void OnMenuSearchChanged(string value) => ApplyMenuFilter();
    partial void OnSelectedCategoryChanged(string value) => ApplyMenuFilter();

    private void ApplyMenuFilter()
    {
        FilteredMenu.Clear();
        var q = (MenuSearch ?? "").Trim();
        IEnumerable<MenuItem> src = Menu;

        if (!string.IsNullOrWhiteSpace(SelectedCategory) &&
            !string.Equals(SelectedCategory, "Todos", StringComparison.OrdinalIgnoreCase))
        {
            src = src.Where(m =>
                string.Equals(m.Categoria, SelectedCategory, StringComparison.OrdinalIgnoreCase));
        }

        if (!string.IsNullOrWhiteSpace(q))
        {
            src = src.Where(m =>
                TextSearch.ContainsIgnoreDiacritics(m.Nome, q) ||
                TextSearch.ContainsIgnoreDiacritics(m.Categoria, q));
        }

        foreach (var m in src) FilteredMenu.Add(m);
    }

    [RelayCommand]
    private void SelectCategory(string? category)
    {
        SelectedCategory = string.IsNullOrWhiteSpace(category) ? "Todos" : category;
    }

    [RelayCommand]
    private void IncrementQty() => Quantity = Math.Min(99, Math.Max(1, Quantity) + 1);

    [RelayCommand]
    private void DecrementQty() => Quantity = Math.Max(1, Quantity - 1);
}
