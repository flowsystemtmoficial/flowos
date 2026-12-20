using System.Windows;
using System.Windows.Controls;
using System.Windows.Media.Imaging;
using GrillFlow.Core;
using GrillFlow.Core.Models;
using MenuItem = GrillFlow.Core.Models.MenuItem;

namespace GrillFlow.App.Views;

public sealed class MenuItemEditorResult
{
    public bool Saved { get; init; }
    public bool Deleted { get; init; }
    public string Nome { get; init; } = "";
    public string Categoria { get; init; } = "Geral";
    public string Descricao { get; init; } = "";
    public decimal Preco { get; init; }
    public string? ImagemUrl { get; init; }
    public bool Ativo { get; init; } = true;
}

/// <summary>Janela de criar/editar item do cardápio (mesmo fluxo visual do Prompt de categoria).</summary>
public partial class MenuItemEditorWindow : Window
{
    private readonly bool _canDelete;
    private string? _imagemUrl;

    public MenuItemEditorResult? Result { get; private set; }

    public MenuItemEditorWindow(MenuItem? item = null)
    {
        InitializeComponent();
        _canDelete = item != null;
        _imagemUrl = item?.ImagemUrl;
        Title = item == null ? "Novo item" : "Editar item";
        TitleText.Text = Title;
        NomeBox.Text = item?.Nome ?? "";
        CategoriaBox.Text = item?.Categoria ?? "Geral";
        DescricaoBox.Text = item?.Descricao ?? "";
        PrecoBox.Text = item == null ? "0" : item.Preco.ToString("0.##", System.Globalization.CultureInfo.InvariantCulture);
        AtivoBox.IsChecked = item?.Ativo ?? true;
        DeleteButton.Visibility = _canDelete ? Visibility.Visible : Visibility.Collapsed;
        ApplyPhoto();
        NomeBox.Focus();
    }

    private void ApplyPhoto()
    {
        var url = MediaUrl.Normalize(_imagemUrl);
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

    private void Save_Click(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(NomeBox.Text))
        {
            ErrorText.Text = "Nome obrigatório";
            return;
        }

        var precoText = PrecoBox.Text.Trim().Replace(',', '.');
        if (!decimal.TryParse(precoText, System.Globalization.NumberStyles.Any,
                System.Globalization.CultureInfo.InvariantCulture, out var preco))
        {
            ErrorText.Text = "Preço inválido";
            return;
        }

        Result = new MenuItemEditorResult
        {
            Saved = true,
            Nome = NomeBox.Text.Trim(),
            Categoria = string.IsNullOrWhiteSpace(CategoriaBox.Text) ? "Geral" : CategoriaBox.Text.Trim(),
            Descricao = DescricaoBox.Text.Trim(),
            Preco = preco,
            ImagemUrl = _imagemUrl,
            Ativo = AtivoBox.IsChecked == true,
        };
        DialogResult = true;
    }

    private void Delete_Click(object sender, RoutedEventArgs e)
    {
        if (MessageBox.Show(this, "Remover este item do cardápio?", "Confirmar",
                MessageBoxButton.YesNo, MessageBoxImage.Question) != MessageBoxResult.Yes)
            return;

        Result = new MenuItemEditorResult { Deleted = true };
        DialogResult = true;
    }

    private void Cancel_Click(object sender, RoutedEventArgs e) => DialogResult = false;
}
