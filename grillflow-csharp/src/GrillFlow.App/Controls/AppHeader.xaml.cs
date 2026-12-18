using System.Windows;
using System.Windows.Controls;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Controls;

public partial class AppHeader : UserControl
{
    public AppHeader() => InitializeComponent();

    // O menu do perfil é um Popup: fecha ao escolher um item (o comando já rodou pelo Command).
    private void OnProfileMenuClick(object sender, RoutedEventArgs e)
    {
        if (DataContext is ShellViewModel shell)
            shell.Header.IsProfileOpen = false;
    }
}
