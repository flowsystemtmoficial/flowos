using CommunityToolkit.Mvvm.ComponentModel;

namespace GrillFlow.App.ViewModels;

public abstract partial class ViewModelBase : ObservableObject
{
    [ObservableProperty]
    private bool isBusy;

    [ObservableProperty]
    private string? errorMessage;

    protected async Task RunBusyAsync(Func<Task> action)
    {
        if (IsBusy) return;
        try
        {
            IsBusy = true;
            ErrorMessage = null;
            await action();
        }
        catch (Exception ex)
        {
            ErrorMessage = GrillFlow.Core.Json.ApiErrorParser.ToUserMessage(ex.Message);
        }
        finally
        {
            IsBusy = false;
        }
    }
}
