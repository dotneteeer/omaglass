/* Omarchy fork: auto-format of input (MathEquation.tidy). */
private int fails = 0;

private void check (string[] typed, string expected)
{
    var eq = new MathEquation ();
    foreach (var t in typed)
        eq.insert (t);
    var got = eq.display;
    if (got != expected)
    {
        stdout.printf ("*FAIL: %s -> '%s', expected '%s'\n", string.joinv ("|", typed), got, expected);
        fails++;
    }
}

int main (string[] args)
{
    Intl.setlocale (LocaleCategory.ALL, "C");
    Gtk.init ();
    check ({"2   +   ( 3 * 4 )  /  5 - 1"}, "2+(3×4)÷5−1");          /* paste */
    check ({"2", " ", "+", " ", "3"}, "2+3");                         /* typed */
    check ({"  sin  (30)"}, "sin(30)");
    check ({"10  kg   in  lb"}, "10 kg in lb");
    check ({"5", " ", "m", "o", "d", " ", "3"}, "5 mod 3");
    check ({"2+3"}, "2+3");
    return fails > 0 ? 1 : 0;
}
