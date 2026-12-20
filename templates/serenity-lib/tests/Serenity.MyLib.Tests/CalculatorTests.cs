namespace Serenity.MyLib.Tests;

public class CalculatorTests
{
    [Fact]
    public void Add_TwoNumbers_ReturnsSum()
    {
        Assert.Equal(3, Calculator.Add(1, 2));
    }
}
