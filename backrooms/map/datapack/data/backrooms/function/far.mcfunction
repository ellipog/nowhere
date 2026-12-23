# Something, somewhere in there, every one to four minutes
execute store result score @s far run random value 1200..4800
execute store result storage backrooms:far x int 1 run random value -30..30
execute store result storage backrooms:far z int 1 run random value -30..30
function backrooms:far_at with storage backrooms:far
