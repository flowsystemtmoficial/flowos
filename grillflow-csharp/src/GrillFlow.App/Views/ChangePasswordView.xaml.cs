using System.Windows;
using System.Windows.Controls;

namespace GrillFlow.App.Views;

public partial class ChangePasswordView : UserControl
{
    public ChangePasswordView() => InitializeComponent();

    private void CurrentBox_OnPasswordChanged(object sender, RoutedEventArgs e)
    {
        if (DataContext is ViewModels.ChangePasswordViewModel vm)
            vm.CurrentPassword = CurrentBox.Password;
    }

    private void NewBox_OnPasswordChanged(object sender, RoutedEventArgs e)
    {
        if (DataContext is ViewModels.ChangePasswordViewModel vm)
            vm.NewPassword = NewBox.Password;
    }

    private void ConfirmBox_OnPasswordChanged(object sender, RoutedEventArgs e)
    {
        if (DataContext is ViewModels.ChangePasswordViewModel vm)
            vm.ConfirmPassword = ConfirmBox.Password;
    }
}
