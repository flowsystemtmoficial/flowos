using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Views;

public partial class SettingsView : UserControl
{
    public SettingsView() => InitializeComponent();

    private void GestaoCard_OnMouseLeftButtonUp(object sender, MouseButtonEventArgs e)
    {
        if (sender is not FrameworkElement { Tag: string key } || string.IsNullOrWhiteSpace(key))
            return;
        if (DataContext is SettingsViewModel vm && vm.OpenModuleCommand.CanExecute(key))
            vm.OpenModuleCommand.Execute(key);
    }
}
