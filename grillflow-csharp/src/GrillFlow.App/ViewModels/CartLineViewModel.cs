using System.Globalization;
using CommunityToolkit.Mvvm.ComponentModel;
using GrillFlow.Core.Models;

namespace GrillFlow.App.ViewModels;

/// <summary>Linha do carrinho da mesa ("Itens não enviados"): só vai para a cozinha ao clicar em Enviar.</summary>
public sealed partial class CartLineViewModel : ObservableObject
{
    private static readonly CultureInfo Pt = CultureInfo.GetCultureInfo("pt-BR");

    public CartLineViewModel(MenuItem item, int qtd)
    {
        MenuItemId = string.IsNullOrWhiteSpace(item.Id) ? null : item.Id;
        Nome = item.Nome;
        Preco = item.Preco;
        ImageUrl = item.ImagemUrl;
        LineId = Guid.NewGuid().ToString("N");
        this.qtd = Math.Max(1, qtd);
    }

    public string LineId { get; }
    public string? MenuItemId { get; }
    public string Nome { get; }
    public decimal Preco { get; }
    public string? ImageUrl { get; }

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(LineTotal), nameof(LineTotalText))]
    private int qtd;

    [ObservableProperty]
    [NotifyPropertyChangedFor(nameof(HasNote))]
    private string? note;

    public bool HasNote => !string.IsNullOrWhiteSpace(Note);
    public decimal LineTotal => Qtd * Preco;
    public string LineTotalText => LineTotal.ToString("C", Pt);
}

/// <summary>Itens já enviados de um mesmo pedido (mesmo horário), para a lista da tela da mesa.</summary>
public sealed record SentOrderGroup(string Header, IReadOnlyList<MesaOrderLine> Lines);
