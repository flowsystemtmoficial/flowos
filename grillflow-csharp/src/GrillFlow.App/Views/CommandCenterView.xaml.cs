using System.Windows;
using System.Windows.Media.Animation;
using GrillFlow.App.ViewModels;

namespace GrillFlow.App.Views;

public partial class CommandCenterView : System.Windows.Controls.UserControl
{
    public CommandCenterView()
    {
        InitializeComponent();
        Loaded += OnLoaded;
        Unloaded += OnUnloaded;
    }

    private void OnLoaded(object sender, RoutedEventArgs e)
    {
        if (DataContext is CommandCenterViewModel vm)
            vm.OnActivated();

        if (TryFindResource("EnterStory") is Storyboard story)
            story.Begin(this);
    }

    private void OnUnloaded(object sender, RoutedEventArgs e)
    {
        if (DataContext is CommandCenterViewModel vm)
            vm.OnDeactivated();
    }
}
