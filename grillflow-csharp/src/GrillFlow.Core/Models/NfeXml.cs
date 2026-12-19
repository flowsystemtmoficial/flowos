using System.Globalization;
using System.Xml.Linq;

namespace GrillFlow.Core.Models;

/// <summary>Item de produto lido do XML da NF-e (xProd, uCom, qCom, vUnCom).</summary>
public sealed record NfeItem(string Name, string Unit, decimal Quantity, decimal UnitCost);

/// <summary>Dados mínimos da NF-e para lançar uma nota de entrada.</summary>
public sealed record NfeData(
    string Number,
    string IssueDateIso,
    string SupplierName,
    string SupplierDocument,
    IReadOnlyList<NfeItem> Items);

public static class NfeXmlReader
{
    /// <summary>Lê o XML da NF-e (com ou sem nfeProc); lança <see cref="FormatException"/> se não for uma NF-e.</summary>
    public static NfeData Parse(string xml)
    {
        XDocument doc;
        try { doc = XDocument.Parse(xml); }
        catch (Exception ex) { throw new FormatException("Arquivo XML inválido.", ex); }

        var inf = doc.Descendants().FirstOrDefault(e => e.Name.LocalName == "infNFe")
                  ?? throw new FormatException("O arquivo não é uma NF-e.");

        var ide = Child(inf, "ide");
        var emit = Child(inf, "emit");
        var number = Text(ide, "nNF");
        var issueRaw = Text(ide, "dhEmi");
        if (issueRaw.Length == 0) issueRaw = Text(ide, "dEmi");
        var issue = issueRaw.Length >= 10 ? issueRaw[..10] : "";
        var supplierName = Text(emit, "xNome");
        if (supplierName.Length == 0) supplierName = Text(emit, "xFant");
        var document = Text(emit, "CNPJ");
        if (document.Length == 0) document = Text(emit, "CPF");

        var items = new List<NfeItem>();
        foreach (var det in inf.Elements().Where(e => e.Name.LocalName == "det"))
        {
            var prod = Child(det, "prod");
            var name = Text(prod, "xProd");
            if (name.Length == 0) continue;
            var qty = Num(Text(prod, "qCom"));
            var unitCost = Num(Text(prod, "vUnCom"));
            items.Add(new NfeItem(name, Text(prod, "uCom"), qty, unitCost));
        }
        if (items.Count == 0) throw new FormatException("A NF-e não tem itens.");
        return new NfeData(number, issue, supplierName, document, items);
    }

    private static XElement? Child(XElement? parent, string name) =>
        parent?.Elements().FirstOrDefault(e => e.Name.LocalName == name);

    private static string Text(XElement? parent, string name) => Child(parent, name)?.Value.Trim() ?? "";

    private static decimal Num(string text) =>
        decimal.TryParse(text, NumberStyles.Number, CultureInfo.InvariantCulture, out var v) ? v : 0m;
}
