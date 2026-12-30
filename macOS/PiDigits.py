#!/usr/bin/env python3
"""Works out the first 100,000 decimal places of pi and writes the web app's js/pidata.js.

That many hold every four-digit number, which the Pi card's Find relies on. It takes a few seconds.
"""
import sys
from pathlib import Path

PLACES = 100_000
SPARE = 20  # Kept while adding up, so rounding never reaches the last place.


def arctan(whole, one):
    """The arctangent of 1/whole, as an integer that many times `one`."""
    term = total = one // whole
    divisor, sign = 3, -1
    while term:
        term //= whole * whole
        total += sign * (term // divisor)
        divisor += 2
        sign = -sign
    return total


def digits(places):
    """The decimal places of pi as text, by Machin's formula."""
    one = 10 ** (places + SPARE)
    return str(4 * (4 * arctan(5, one) - arctan(239, one)) // 10 ** SPARE)[1:]


if __name__ == '__main__':
    if hasattr(sys, 'set_int_max_str_digits'):
        sys.set_int_max_str_digits(0)
    places = digits(PLACES)
    assert len(places) == PLACES and all(f'{number:04}' in places for number in range(10_000))
    target = Path(__file__).resolve().parent.parent / 'web/js/pidata.js'
    target.write_text(f"// The first 100,000 decimal places of pi. Written by macOS/PiDigits.py.\nexport default '{places}';\n", encoding='utf-8')
