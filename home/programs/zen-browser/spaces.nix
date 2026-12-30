let
  theme = red: green: blue: {
    colors = [
      {
        inherit red green blue;
        type = "explicit-lightness";
        lightness = 50;
      }
    ];
  };
in
{
  Daily = {
    position = 1000;
    icon = "🏠";
    theme = theme 137 180 250;
  };
  Dev = {
    position = 2000;
    icon = "💻";
    theme = theme 166 227 161;
  };
  Lab = {
    position = 3000;
    icon = "🧪";
    theme = theme 203 166 247;
  };
}
