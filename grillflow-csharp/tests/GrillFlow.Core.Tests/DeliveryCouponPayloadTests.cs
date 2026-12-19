using GrillFlow.Core.Models;
using GrillFlow.Core.Services;
using Xunit;

namespace GrillFlow.Core.Tests;

public sealed class DeliveryCouponPayloadTests
{
    private static DeliveryCreateRequest Request(string? code, decimal couponDiscount, decimal discount = 0) => new(
        DeliveryKind.Balcao,
        [new DeliveryLineInput(null, "Açaí", 20m, 2)],
        CustomerName: "Balcão",
        Payment: new DeliveryPaymentInput("p1", "Pix", "pix"),
        RequirePayment: true,
        Discount: discount,
        CouponCode: code,
        CouponDiscount: couponDiscount);

    [Fact]
    public void Total_discounts_both_manual_and_coupon()
    {
        var r = Request("PROMO10", 4m, discount: 3m);
        Assert.Equal(33m, r.Total);
        Assert.Null(r.Validate());
    }

    [Fact]
    public void Validate_rejects_discounts_above_the_total()
    {
        Assert.NotNull(Request("PROMO10", 30m, discount: 20m).Validate());
    }

    [Fact]
    public void Create_payload_sends_only_the_coupon_code_not_the_amount()
    {
        var args = (Dictionary<string, object?>)DeliveryPayloads.Create(Request("PROMO10", 4m));
        Assert.Equal("PROMO10", args["couponCode"]);
        Assert.False(args.ContainsKey("discount"));
        Assert.False(args.ContainsKey("couponDiscount"));
    }

    [Fact]
    public void Create_payload_omits_coupon_when_none()
    {
        var args = (Dictionary<string, object?>)DeliveryPayloads.Create(Request(null, 0m));
        Assert.False(args.ContainsKey("couponCode"));
    }
}
