using System.Windows.Controls;
using System.Windows.Input;
using CommunityToolkit.Mvvm.Input;
using GrillFlow.App.ViewModels;
using GrillFlow.Core.Models;

namespace GrillFlow.App.Views;

public partial class MesasView : UserControl
{
    public MesasView()
    {
        InitializeComponent();
        Loaded += MesasView_OnLoaded;
        Unloaded += MesasView_OnUnloaded;
        DataContextChanged += (_, args) =>
        {
            if (args.OldValue is MesasViewModel oldVm)
                oldVm.StopLiveRefresh();
        };
    }

    private async void MesasView_OnLoaded(object sender, System.Windows.RoutedEventArgs e)
    {
        if (DataContext is not MesasViewModel vm) return;
        if (vm.LoadCommand is IAsyncRelayCommand asyncCmd)
            await asyncCmd.ExecuteAsync(null);
        else if (vm.LoadCommand.CanExecute(null))
            vm.LoadCommand.Execute(null);
        vm.StartLiveRefresh();
    }

    private void MesasView_OnUnloaded(object sender, System.Windows.RoutedEventArgs e)
    {
        if (DataContext is MesasViewModel vm)
            vm.StopLiveRefresh();
    }

    private async void MesasList_OnMouseDoubleClick(object sender, MouseButtonEventArgs e)
    {
        if (DataContext is not MesasViewModel vm) return;
        if (MesasList.SelectedItem is not GrillTable table) return;
        if (vm.OpenOrSelectCommand is IAsyncRelayCommand asyncCmd)
            await asyncCmd.ExecuteAsync(table);
        else
            vm.OpenOrSelectCommand.Execute(table);
    }
}
