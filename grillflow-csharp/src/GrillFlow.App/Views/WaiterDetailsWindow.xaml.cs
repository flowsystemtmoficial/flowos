using System.Windows;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Views;

public partial class WaiterDetailsWindow : Window
{
    public WaiterDetailsWindow(WaiterDetailsViewModel vm)
    {
        InitializeComponent();
        DataContext = vm;
        vm.CloseRequested += () => Close();
        Loaded += (_, _) => vm.LoadCommand.Execute(null);
    }
}
