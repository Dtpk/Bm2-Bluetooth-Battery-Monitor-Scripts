# Bm2-Bluetooth-Battery-Monitor-Scripts
Nothing fancy just scripts for the bm2 battery monitor based on another project by KrystianD install python then "chmod +x scriptname.sh" then "./scriptname" to start.

I suggest running the scripts in a folder they set up a python script and a .venv for you automatically.

bm2.sh just sets up a .venv and shows the output right away from the monitor in the terminal nothing fancy a little bit of clean up so it just shows the voltage on one line.

bm2SMART.sh is a work in progress script it will account for sag while the battery is under load and show percentage of the battery based on its estimates 50% should be your cut off not 0% if you use this one at 50% your at 12.2 or 12.1% battery. "Again this thing isn't a shunt but with some rough math can be used to get a pretty good estimate still could be improved."

JUST-run-bm2.sh this is for if you already have the .venv set up lets you modify the python and doesn't set it up fresh each time like the others this is just useful for quick edits or piping the voltage out to other things like logs or really anything.



Original repository if you wanna learn more about how they did this. 
https://github.com/KrystianD/bm2-battery-monitor
