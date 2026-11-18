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

/* Digit grouping: "|" in expected marks the cursor; typed "<" = Backspace, ">" = Delete, "←" = cursor left. */
private void check_group (string[] typed, string expected)
{
    var eq = new MathEquation ();
    eq.show_thousands_separators = true;
    foreach (var t in typed)
    {
        Gtk.TextIter it;
        eq.get_iter_at_mark (out it, eq.get_insert ());
        if (t == "<")
            eq.backspace ();
        else if (t == ">")
        {
            var end = it;
            end.forward_char ();
            eq.delete_interactive (ref it, ref end, true);
        }
        else if (t == "←")
        {
            it.backward_char ();
            eq.place_cursor (it);
        }
        else
            eq.insert (t);
    }
    int cursor;
    eq.get ("cursor-position", out cursor, null);
    var got = eq.display;
    got = got.splice (got.index_of_nth_char (cursor), got.index_of_nth_char (cursor), "|");
    if (got != expected)
    {
        stdout.printf ("*FAIL: %s -> '%s', expected '%s'\n", string.joinv (",", typed), got, expected);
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
    check_group ({"1", "0", "0", "0", "0"}, "10 000|");
    check_group ({"10 000"}, "10 000|");
    check_group ({"1", "0", " ", "0", "0", "0"}, "10 000|");
    check_group ({"1234567"}, "1 234 567|");
    check_group ({"1000", "←", "←", "←", "5"}, "15| 000");     /* typed before the separator */
    check_group ({"1000", "←", "←", "←", "←", "←", "5"}, "5|1 000");
    check_group ({"10000", "←", "←", "←", "<"}, "1| 000");     /* Backspace over "10 |000" removes the 0 */
    check_group ({"10000", "←", "←", "←", "←", ">"}, "1 0|00"); /* Delete over "10| 000" removes the next 0 */
    check_group ({"12345", "<"}, "1 234|");
    check_group ({"2×1000+3.14159"}, "2×1 000+3.14159|");
    check_group ({"10 kg in lb"}, "10 kg in lb|");
    return fails > 0 ? 1 : 0;
}
