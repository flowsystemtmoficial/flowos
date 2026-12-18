using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using FgaDashboard.App.Models;
using FgaDashboard.App.Services;

namespace FgaDashboard.App.Views;

/// <summary>Busca global (Ctrl+K): filtra qualquer produto/ferramenta do catálogo e abre a página dele.</summary>
public partial class SearchPaletteWindow : Window
{
    private readonly Action<string> _open;
    private bool _closing;

    public SearchPaletteWindow(Window owner, Action<string> open)
    {
        InitializeComponent();
        _open = open;
        Owner = owner;
        Left = owner.Left + (owner.ActualWidth - Width) / 2;
        Top = owner.Top + 110;
        if (owner.WindowState == WindowState.Maximized)
        {
            Left = (SystemParameters.WorkArea.Width - Width) / 2;
            Top = 110;
        }
        Loaded += (_, _) => { Query.Focus(); Refilter(); };
    }

    private void Refilter()
    {
        var q = Query.Text.Trim();
        var items = CatalogService.Modules.Where(m => q.Length == 0
            || m.Label.Contains(q, StringComparison.OrdinalIgnoreCase)
            || m.Key.Contains(q, StringComparison.OrdinalIgnoreCase)
            || m.Description.Contains(q, StringComparison.OrdinalIgnoreCase)
            || m.Infra.Contains(q, StringComparison.OrdinalIgnoreCase)).ToList();
        Results.ItemsSource = items;
        if (items.Count > 0) Results.SelectedIndex = 0;
    }

    private void Query_TextChanged(object sender, TextChangedEventArgs e) => Refilter();

    private void Choose()
    {
        if (Results.SelectedItem is not ModuleDef module) return;
        CloseOnce();
        _open(module.Key);
    }

    private void CloseOnce()
    {
        if (_closing) return;
        _closing = true;
        Close();
    }

    private void Results_MouseDoubleClick(object sender, MouseButtonEventArgs e) => Choose();

    private void Window_Deactivated(object? sender, EventArgs e) => CloseOnce();

    private void Window_PreviewKeyDown(object sender, KeyEventArgs e)
    {
        switch (e.Key)
        {
            case Key.Escape: CloseOnce(); e.Handled = true; break;
            case Key.Enter: Choose(); e.Handled = true; break;
            case Key.Down: Move(1); e.Handled = true; break;
            case Key.Up: Move(-1); e.Handled = true; break;
        }
    }

    private void Move(int delta)
    {
        var count = Results.Items.Count;
        if (count == 0) return;
        Results.SelectedIndex = Math.Clamp(Results.SelectedIndex + delta, 0, count - 1);
        Results.ScrollIntoView(Results.SelectedItem);
    }
}
