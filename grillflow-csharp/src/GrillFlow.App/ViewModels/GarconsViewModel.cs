using GrillFlow.App.Services;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Garçons: a tela da Equipe restrita ao cargo Garçom (criar, editar, ativar/desativar).</summary>
public sealed class GarconsViewModel : EquipeViewModel
{
    public GarconsViewModel(GrillApiService api, IDialogService dialogs) : base(api, dialogs) { }

    public override string Title => "Garçons";
    public override string Subtitle => "Garçons que lançam pedidos nas mesas e recebem o acerto de comissão.";

    protected override bool Include(Employee employee) =>
        string.Equals(employee.Role, "Garçom", StringComparison.OrdinalIgnoreCase);
}
