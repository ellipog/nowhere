execute as @a[tag=!backrooms] at @s run function backrooms:join
execute as @a[scores={left=1..}] run function backrooms:again

# The level repeats every 60 blocks: past its edge you're back on the other side of it
execute as @a[x=-300,dx=297,y=50,dy=40,z=-400,dz=800] at @s run tp @s ~60 ~ ~
execute as @a[x=62,dx=300,y=50,dy=40,z=-400,dz=800] at @s run tp @s ~-60 ~ ~
execute as @a[z=-300,dz=297,y=50,dy=40,x=-400,dx=800] at @s run tp @s ~ ~ ~60
execute as @a[z=62,dz=300,y=50,dy=40,x=-400,dx=800] at @s run tp @s ~ ~ ~-60

# One looks through the camcorder while one holds it
execute as @a[tag=!filming] if items entity @s weapon.* *[item_model="camcorder:camcorder"] run function backrooms:camera_up
execute as @a[tag=filming] unless items entity @s weapon.* *[item_model="camcorder:camcorder"] run function backrooms:camera_down

# What one hears. The loops fade in and out, so each starts a little before the last one ends
scoreboard players remove @a hum 1
execute as @a unless score @s hum matches 1.. at @s run function backrooms:hum
scoreboard players remove @a[tag=filming] tape 1
execute as @a[tag=filming] unless score @s tape matches 1.. at @s run function backrooms:tape
scoreboard players remove @a far 1
execute as @a unless score @s far matches 1.. at @s run function backrooms:far
scoreboard players remove #lamps buzz 1
execute unless score #lamps buzz matches 1.. run function backrooms:lamps
