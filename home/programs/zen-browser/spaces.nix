let
  # Match the Work space in the local Arch Linux Zen profile.
  theme = {
    type = "gradient";
    opacity = 0.5;
    texture = 0.0;
    colors = [
      {
        red = 0;
        green = 0;
        blue = 0;
        position = {
          x = 180;
          y = 180;
        };
        algorithm = "floating";
        type = "explicit-black-white";
        lightness = 0;
        custom = false;
        primary = true;
      }
    ];
  };
in
{
  Daily = {
    position = 1000;
    icon = "🏠";
    inherit theme;
  };
  Dev = {
    position = 2000;
    icon = "💻";
    inherit theme;
  };
  Lab = {
    position = 3000;
    icon = "🧪";
    inherit theme;
  };
}
