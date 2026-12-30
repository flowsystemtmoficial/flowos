using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Threading;
using GrillFlow.App.ViewModels;
using GrillFlow.Core.Models;

namespace GrillFlow.App.Views;

/// <summary>Cadastro de produtos. A tela se atualiza sozinha enquanto está visível.</summary>
public partial class CardapioView : UserControl
{
    private static readonly TimeSpan RefreshEvery = TimeSpan.FromSeconds(20);

    private readonly DispatcherTimer _refresh = new() { Interval = RefreshEvery };

    public CardapioView()
    {
        InitializeComponent();
        _refresh.Tick += (_, _) =>
        {
            if (DataContext is CardapioViewModel vm && IsVisible)
                vm.RefreshCommand.Execute(null);
        };
        Loaded += (_, _) => _refresh.Start();
        Unloaded += (_, _) => _refresh.Stop();
    }

    private void Grid_MouseDoubleClick(object sender, MouseButtonEventArgs e)
    {
        // Ignora cliques nos botões de ação; só abre ao dar duplo clique na linha.
        if (e.OriginalSource is System.Windows.DependencyObject d &&
            System.Windows.Media.VisualTreeHelper.GetParent(d) is not null &&
            FindParent<Button>(d) is not null) return;

        if (DataContext is CardapioViewModel vm && vm.SelectedItem is GrillFlow.Core.Models.MenuItem item)
            vm.OpenItemCommand.Execute(item);
    }

    private static T? FindParent<T>(System.Windows.DependencyObject? child) where T : System.Windows.DependencyObject
    {
        while (child is not null)
        {
            if (child is T t) return t;
            child = System.Windows.Media.VisualTreeHelper.GetParent(child);
        }
        return null;
    }
}
