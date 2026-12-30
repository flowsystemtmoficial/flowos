using System.Windows.Controls;
using System.Windows.Threading;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Views;

/// <summary>Cadastro de categorias. A tela se atualiza sozinha enquanto está visível.</summary>
public partial class CategoriasProdutoView : UserControl
{
    private static readonly TimeSpan RefreshEvery = TimeSpan.FromSeconds(20);

    private readonly DispatcherTimer _refresh = new() { Interval = RefreshEvery };

    public CategoriasProdutoView()
    {
        InitializeComponent();
        _refresh.Tick += (_, _) =>
        {
            if (DataContext is CategoriasProdutoViewModel vm && IsVisible)
                vm.RefreshCommand.Execute(null);
        };
        Loaded += (_, _) => _refresh.Start();
        Unloaded += (_, _) => _refresh.Stop();
    }
}
