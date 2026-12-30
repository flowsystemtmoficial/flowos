using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using GrillFlow.Core.Models;
using GrillFlow.Core.Services;

namespace GrillFlow.App.ViewModels;

/// <summary>Linha do carrinho da mesa ou comanda ("Itens não enviados"): só vai para a cozinha ao clicar em Enviar.</summary>
public sealed partial class CartLineViewModel : ObservableObject
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public CartLineViewModel(MenuItem item, int qtd, IReadOnlyList<ChosenOption>? options = null, string? note = null)
    {
        Options = options ?? [];
        this.note = note;
        MenuItemId = string.IsNullOrWhiteSpace(item.Id) ? null : item.Id;
        Nome = item.Nome;
        Preco = MenuOptionRules.UnitPrice(item.Preco, Options);
        ImageUrl = item.ImagemUrl;
        LineId = Guid.NewGuid().ToString("N");
        this.qtd = Math.Max(1, qtd);
    }

    public string LineId { get; }
    public string? MenuItemId { get; }
    public string Nome { get; }
    public decimal Preco { get; }
    public IReadOnlyList<ChosenOption> Options { get; }
    public string? ImageUrl { get; }

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(LineTotal), nameof(LineTotalText))]
    private int qtd;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(Detail), nameof(HasDetail))]
    private string? note;

    /// <summary>Opções escolhidas e observação, como saem na tela e na cozinha.</summary>
    public string? Detail => MenuOptionRules.KitchenNote(Options, Note);
    public bool HasDetail => Detail != null;
    /// <summary>Sem opções nem observação: repetir o produto soma na mesma linha.</summary>
    public bool IsPlain => Options.Count == 0 && string.IsNullOrWhiteSpace(Note);
    public decimal LineTotal => Qtd * Preco;
    public string LineTotalText => LineTotal.ToString("C", Pt);
}

/// <summary>Itens já enviados de um mesmo pedido (mesmo horário), para a lista da tela da mesa.</summary>
public sealed record SentOrderGroup(string Header, IReadOnlyList<MesaOrderLine> Lines);
