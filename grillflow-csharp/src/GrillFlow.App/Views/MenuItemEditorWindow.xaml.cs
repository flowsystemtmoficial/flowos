using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media.Imaging;
using GrillFlow.App.ViewModels;
using GrillFlow.Core;
using GrillFlow.Core.Logging;
using GrillFlow.Core.Models;
using MenuItem = GrillFlow.Core.Models.MenuItem;

namespace GrillFlow.App.Views;

public sealed class MenuItemEditorResult
{
    public bool Saved { get; init; }
    public bool Deleted { get; init; }
    public string Nome { get; init; } = "";
    public string Categoria { get; init; } = "";
    public string Descricao { get; init; } = "";
    public decimal Preco { get; init; }
    public string? ImagemUrl { get; init; }
    public bool Ativo { get; init; } = true;

    /// <summary>Grupo de opções (id) → se deve valer para este produto.</summary>
    public IReadOnlyDictionary<string, bool> Grupos { get; init; } = new Dictionary<string, bool>();
}

/// <summary>Janela de criar/editar item do cardápio (mesmo fluxo visual do Prompt de categoria).</summary>
public partial class MenuItemEditorWindow : Window
{
    private const string NoCategory = "Escolha";
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    private readonly Func<byte[], string, Task<string>> _uploadPhoto;
    private readonly List<OptionGroupDef> _groups;
    private readonly HashSet<string> _linked;
    private readonly IReadOnlyList<MenuItem> _products;
    private readonly Func<OptionGroupDef, Task<string>> _saveGroup;
    private string? _imagemUrl;

    public MenuItemEditorResult? Result { get; private set; }

    public MenuItemEditorWindow(MenuItem? item, IReadOnlyList<string> categorias,
        Func<byte[], string, Task<string>> uploadPhoto, IReadOnlyList<OptionGroupDef> grupos,
        IReadOnlyList<MenuItem> products, Func<OptionGroupDef, Task<string>> saveGroup)
    {
        InitializeComponent();
        _uploadPhoto = uploadPhoto;
        _groups = grupos.ToList();
        _linked = _groups.Where(g => item != null && g.ProdutoIds.Contains(item.Id)).Select(g => g.Id).ToHashSet();
        _products = products;
        _saveGroup = saveGroup;
        RenderGroups();
        _imagemUrl = item?.ImagemUrl;
        Title = item == null ? "Novo produto" : "Editar produto";
        TitleText.Text = Title;
        NomeBox.Text = item?.Nome ?? "";
        // Categoria desativada ou inexistente volta para "Escolha": senão o item some da tela do garçom.
        CategoriaBox.ItemsSource = categorias.Prepend(NoCategory).ToList();
        CategoriaBox.SelectedItem = categorias.FirstOrDefault(c =>
            string.Equals(c, item?.Categoria, StringComparison.OrdinalIgnoreCase)) ?? NoCategory;
        DescricaoBox.Text = item?.Descricao ?? "";
        PrecoBox.Text = item == null || item.Preco <= 0 ? "" : FormatPrice(item.Preco);
        AtivoBox.IsChecked = item?.Ativo ?? true;
        DeleteButton.Visibility = item != null ? Visibility.Visible : Visibility.Collapsed;
        ApplyPhoto();
        NomeBox.Focus();
    }

    private void ApplyPhoto()
    {
        var url = MediaUrl.Normalize(_imagemUrl);
        PhotoButton.Content = url is null ? "Adicionar foto" : "Trocar foto";
        RemovePhotoButton.Visibility = url is null ? Visibility.Collapsed : Visibility.Visible;
        if (url is null)
        {
            PhotoImage.Source = null;
            PhotoPlaceholder.Visibility = Visibility.Visible;
            return;
        }

        try
        {
            var bmp = new BitmapImage();
            bmp.BeginInit();
            bmp.UriSource = new Uri(url, UriKind.Absolute);
            bmp.DecodePixelWidth = 480;
            bmp.CacheOption = BitmapCacheOption.OnLoad;
            bmp.EndInit();
            if (bmp.CanFreeze) bmp.Freeze();
            PhotoImage.Source = bmp;
            PhotoPlaceholder.Visibility = Visibility.Collapsed;
        }
        catch
        {
            PhotoImage.Source = null;
            PhotoPlaceholder.Visibility = Visibility.Visible;
        }
    }

    private void RenderGroups()
    {
        GroupsPanel.Children.Clear();
        AddGroupList("Variações e tamanhos", true);
        AddGroupList("Adicionais", false);
    }

    private void AddGroupList(string title, bool variation)
    {
        TextBlock Muted(string text, Thickness margin) => new()
        {
            Text = text, Margin = margin, FontSize = 11,
            Foreground = new System.Windows.Media.SolidColorBrush(System.Windows.Media.Color.FromRgb(0x9A, 0xA0, 0xA6)),
        };

        GroupsPanel.Children.Add(Muted(title, new Thickness(0, 4, 0, 4)));
        var list = _groups.Where(g => g.IsVariation == variation)
            .OrderBy(g => g.Nome, StringComparer.CurrentCultureIgnoreCase).ToList();
        if (list.Count == 0)
            GroupsPanel.Children.Add(Muted("Nenhum cadastrado ainda.", new Thickness(0, 0, 0, 4)));

        foreach (var group in list)
        {
            var label = group.Ativo ? group.Nome : $"{group.Nome} (inativo)";
            var options = string.Join(", ", group.Opcoes.Where(o => o.Ativo).Select(o => o.Nome));
            if (options.Length > 0) label += $" — {options}";

            var box = new CheckBox
            {
                Content = new TextBlock { Text = label, TextWrapping = TextWrapping.Wrap },
                IsChecked = _linked.Contains(group.Id),
                Foreground = System.Windows.Media.Brushes.White,
                Margin = new Thickness(0, 0, 0, 6),
            };
            box.Checked += (_, _) => _linked.Add(group.Id);
            box.Unchecked += (_, _) => _linked.Remove(group.Id);
            GroupsPanel.Children.Add(box);
        }
    }

    private async void NewVariation_Click(object sender, RoutedEventArgs e) => await NewGroupAsync(OptionGroup.VariationType);

    private async void NewAddon_Click(object sender, RoutedEventArgs e) => await NewGroupAsync(OptionGroup.AddonType);

    /// <summary>O grupo é salvo na hora; o vínculo com este produto é gravado junto com o produto.</summary>
    private async Task NewGroupAsync(string tipo)
    {
        var window = new OptionGroupEditorWindow(null, tipo, _products) { Owner = this };
        if (window.ShowDialog() != true || window.Result is not { } group) return;

        NewVariationButton.IsEnabled = NewAddonButton.IsEnabled = SaveButton.IsEnabled = false;
        try
        {
            group.Id = await _saveGroup(group);
            _groups.Add(group);
            _linked.Add(group.Id);
            ErrorText.Text = "";
            RenderGroups();
        }
        catch (Exception ex)
        {
            AppLog.Error("Cardapio", "Falha ao salvar o grupo de opções", ex);
            ErrorText.Text = "Não foi possível salvar o grupo. Verifique a internet.";
        }
        finally
        {
            NewVariationButton.IsEnabled = NewAddonButton.IsEnabled = SaveButton.IsEnabled = true;
        }
    }

    private static string FormatPrice(decimal value) => "R$ " + value.ToString("N2", Pt);

    private static bool TryReadPrice(string text, out decimal value)
    {
        var raw = text.Replace("R$", "").Trim();
        // "4.50" (teclado numérico) vale 4,50; "1.500" continua sendo mil e quinhentos.
        if (!raw.Contains(',')) raw = Regex.Replace(raw, @"\.(\d{1,2})$", ",$1");
        return OrderScreenViewModel.TryParseMoney(raw, out value);
    }

    private void PrecoBox_TextChanged(object sender, TextChangedEventArgs e) =>
        PrecoHint.Visibility = PrecoBox.Text.Length == 0 ? Visibility.Visible : Visibility.Collapsed;

    private void PrecoBox_LostFocus(object sender, RoutedEventArgs e)
    {
        if (PrecoBox.Text.Trim().Length > 0 && TryReadPrice(PrecoBox.Text, out var value))
            PrecoBox.Text = FormatPrice(value);
    }

    private async void Photo_Click(object sender, RoutedEventArgs e)
    {
        var dialog = new Microsoft.Win32.OpenFileDialog
        {
            Title = "Foto do produto",
            Filter = "Imagens (*.jpg, *.png, *.webp)|*.jpg;*.jpeg;*.png;*.webp",
        };
        if (dialog.ShowDialog(this) != true) return;

        ErrorText.Text = "Enviando foto...";
        PhotoButton.IsEnabled = SaveButton.IsEnabled = false;
        try
        {
            var type = Path.GetExtension(dialog.FileName).ToLowerInvariant() switch
            {
                ".png" => "image/png",
                ".webp" => "image/webp",
                _ => "image/jpeg",
            };
            _imagemUrl = await _uploadPhoto(await File.ReadAllBytesAsync(dialog.FileName), type);
            ErrorText.Text = "";
            ApplyPhoto();
        }
        catch (Exception ex)
        {
            AppLog.Error("Cardapio", "Falha ao enviar a foto do produto", ex);
            ErrorText.Text = "Não foi possível enviar a foto. Verifique a internet ou salve sem foto.";
        }
        finally
        {
            PhotoButton.IsEnabled = SaveButton.IsEnabled = true;
        }
    }

    private void RemovePhoto_Click(object sender, RoutedEventArgs e)
    {
        _imagemUrl = null;
        ApplyPhoto();
    }

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(NomeBox.Text))
        {
            ErrorText.Text = "Nome obrigatório";
            return;
        }

        if (CategoriaBox.SelectedItem is not string categoria || categoria == NoCategory)
        {
            ErrorText.Text = CategoriaBox.Items.Count > 1
                ? "Escolha a categoria"
                : "Crie uma categoria antes, no botão + Categoria";
            return;
        }

        if (!TryReadPrice(PrecoBox.Text, out var preco) || preco <= 0)
        {
            ErrorText.Text = "Informe um preço maior que zero";
            return;
        }

        Result = new MenuItemEditorResult
        {
            Saved = true,
            Nome = NomeBox.Text.Trim(),
            Categoria = categoria,
            Descricao = DescricaoBox.Text.Trim(),
            Preco = preco,
            ImagemUrl = _imagemUrl,
            Ativo = AtivoBox.IsChecked == true,
            Grupos = _groups.ToDictionary(g => g.Id, g => _linked.Contains(g.Id)),
        };
        DialogResult = true;
    }

    private void Delete_Click(object sender, RoutedEventArgs e)
    {
        Result = new MenuItemEditorResult { Deleted = true };
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
