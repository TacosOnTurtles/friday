import Testing
@testable import PhoneKit

@Test func sumsAreExact() {
    for (said, answer) in [("what's 18 percent of 2450", "That's 441"), ("what is 7 times 8 plus 3", "That's 59"), ("(2+3)*4", "That's 20"), ("1,200 divided by 5", "That's 240"), ("how many kilometers is 10 miles", "10 miles is 16.09 kilometers"), ("convert 100 fahrenheit to celsius", "100 degrees Fahrenheit is 37.78 degrees Celsius"), ("5 minus 8", "That's -3")] { #expect(Sums.answer(said) == answer, "\(said)") }
    for said in ["convert 50 dollars to rupees", "2026", "5 / 0", "10 miles in kilograms", "what's 5", "30-12-2026 plan", "call 98765 43210"] { #expect(Sums.answer(said) == nil, "\(said)") }
}
