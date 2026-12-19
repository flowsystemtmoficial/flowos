using GrillFlow.Core.Models;
using Xunit;

namespace GrillFlow.Core.Tests;

public class NfeXmlTests
{
    private const string Sample = """
        <nfeProc xmlns="http://www.portalfiscal.inf.br/nfe"><NFe><infNFe Id="NFe1">
          <ide><nNF>12</nNF><dhEmi>2019-09-02T10:00:00-03:00</dhEmi></ide>
          <emit><CNPJ>03083916001112</CNPJ><xNome>OPERGEL LOUVEIRA</xNome></emit>
          <det nItem="1"><prod><xProd>Coca-Cola lata</xProd><uCom>CX</uCom><qCom>3.0000</qCom><vUnCom>25.0000</vUnCom></prod></det>
          <det nItem="2"><prod><xProd>Arroz</xProd><uCom>KG</uCom><qCom>10.5000</qCom><vUnCom>4.2000</vUnCom></prod></det>
        </infNFe></NFe></nfeProc>
        """;

    [Fact]
    public void Parse_LeCabecalhoEItens()
    {
        var nfe = NfeXmlReader.Parse(Sample);
        Assert.Equal("12", nfe.Number);
        Assert.Equal("2019-09-02", nfe.IssueDateIso);
        Assert.Equal("OPERGEL LOUVEIRA", nfe.SupplierName);
        Assert.Equal("03083916001112", nfe.SupplierDocument);
        Assert.Equal(2, nfe.Items.Count);
        Assert.Equal(new NfeItem("Arroz", "KG", 10.5m, 4.2m), nfe.Items[1]);
    }

    [Fact]
    public void Parse_RejeitaArquivoQueNaoEhNfe()
    {
        Assert.Throws<FormatException>(() => NfeXmlReader.Parse("<a/>"));
        Assert.Throws<FormatException>(() => NfeXmlReader.Parse("não é xml"));
    }
}
