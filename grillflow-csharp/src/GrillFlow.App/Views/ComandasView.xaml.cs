namespace GrillFlow.App.Views;

public partial class ComandasView : System.Windows.Controls.UserControl
{
    public ComandasView()
    {
        InitializeComponent();
        Loaded += (_, _) => (DataContext as ViewModels.ComandasViewModel)?.Attach();
        Unloaded += (_, _) => (DataContext as ViewModels.ComandasViewModel)?.Detach();
    }
}
