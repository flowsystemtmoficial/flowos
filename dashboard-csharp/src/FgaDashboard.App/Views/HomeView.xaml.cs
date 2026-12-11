using System.Windows.Controls;

namespace FgaDashboard.App.Views;

public partial class HomeView : UserControl
{
    public HomeView()
    {
        InitializeComponent();
    }

    private void ViewDownloads_Click(object sender, System.Windows.RoutedEventArgs e) => DownloadsPanel.BringIntoView();
}
