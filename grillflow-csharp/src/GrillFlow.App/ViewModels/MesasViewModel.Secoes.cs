using GrillFlow.Core.Models;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;

namespace GrillFlow.App.ViewModels;

public sealed partial class MesasViewModel
{
    public const string SecaoAtendimento = "Atendimento";
    public const string SecaoFinalizadas = "Finalizadas";
    public const string SecaoCanceladas = "Canceladas";

    private MesasFinalizadasViewModel? _finalizadas;
    private MesasCanceladasViewModel? _canceladas;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(IsAtendimento), nameof(IsFinalizadas), nameof(IsCanceladas))]
    private string section = SecaoAtendimento;

    public bool IsAtendimento => Section == SecaoAtendimento;
    public bool IsFinalizadas => Section == SecaoFinalizadas;
    public bool IsCanceladas => Section == SecaoCanceladas;

    public MesasFinalizadasViewModel Finalizadas => _finalizadas ??= new MesasFinalizadasViewModel(_api, _dialogs);
    public MesasCanceladasViewModel Canceladas => _canceladas ??= new MesasCanceladasViewModel(_api, _dialogs);

    [RelayCommand]
    private async Task SelectSectionAsync(string? name)
    {
        if (string.IsNullOrWhiteSpace(name) || name == Section) return;
        Section = name;
        switch (name)
        {
            case SecaoFinalizadas:
                Finalizadas.SelectedDate = HistoryFormat.CurrentBusinessDay();
                await Finalizadas.LoadAsync();
                break;
            case SecaoCanceladas:
                Canceladas.SelectedDate = HistoryFormat.CurrentBusinessDay();
                await Canceladas.LoadAsync();
                break;
            default:
                if (LoadCommand.CanExecute(null)) LoadCommand.Execute(null);
                break;
        }
    }
}
