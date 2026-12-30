using System.Windows;
using System.Windows.Input;
using System.Windows.Threading;

namespace GrillFlow.App.Views;

public partial class CaixaView : System.Windows.Controls.UserControl
{
    public CaixaView()
    {
        InitializeComponent();
        Loaded += (_, _) => FocusSearch();
        IsVisibleChanged += (_, _) => { if (IsVisible) FocusSearch(); };
    }

    // Depois do layout, senão o foco se perde na troca de tela.
    private void FocusSearch() =>
        Dispatcher.BeginInvoke(DispatcherPriority.Input, () => Keyboard.Focus(SearchBox));

    private void OnSaleClick(object sender, RoutedEventArgs e) => FocusSearch();
}
