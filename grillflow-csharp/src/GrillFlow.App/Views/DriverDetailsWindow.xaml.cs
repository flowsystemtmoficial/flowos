using System.Windows;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Views;

public partial class DriverDetailsWindow : Window
{
    public DriverDetailsWindow(DriverDetailsViewModel vm)
    {
        InitializeComponent();
        DataContext = vm;
        vm.CloseRequested += () => Close();
        Loaded += (_, _) => vm.LoadCommand.Execute(null);
    }
}
