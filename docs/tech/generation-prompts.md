# Generation prompts

Ready-to-paste prompts for the queued Higgsfield jobs in `assets.md` ("What to generate when credits reset"). Nothing here has been run. Check the live price and the balance first, then run the rows in the order `assets.md` gives.

Every prompt keeps to the brand: white and cool grey, one red accent at most, no beige, cream, sand or brown. No logos, badges, plates, real brands or text.

## Shared rules

- Walkers: full body, A-pose, arms out at about 30 degrees, feet apart, plain white background, even light, no shadow on the floor. Model: `gpt_image_2_6` (0.75 credits), then Hyper3D Rodin Gen-2.5 Fast, `ta_pose`, tier Low, Shaded, 10K triangles.
- Cars: side view and three-quarter view on plain white, even light, no people, no logos, no plates. Model: `gpt_image_2_5` (0.25 credits), then image to 3D, textured (30 credits).
- Credit every model in `godot/assets/audio/CREDITS.txt` as made with Higgsfield, and check Higgsfield's commercial terms before shipping.

## Walkers (row 1, 12 looks, 3.75 credits each)

Base prompt, then one line per look:

> Full-body character, A-pose, arms out at about 30 degrees, feet apart, standing on plain white. Realistic proportions, Vancouver street clothes, cool grey and white palette, no beige, cream, sand or brown. Even studio light, no shadow on the floor. No text, no logos.

1. Woman in her 20s, slim and athletic, dark hair in a ponytail, grey rain jacket, white sneakers.
2. Man in his 30s, stocky, short beard, black toque, charcoal hoodie, jeans.
3. Woman in her 60s, average build, short grey bob, white cardigan, grey trousers.
4. Man in his 70s, thin, flat cap, navy windbreaker, dark grey trousers.
5. Teenage girl, about 16, slim, long straight hair, white backpack straps on the shoulders, grey hoodie.
6. Man in his 40s, tall and heavy-set, white shirt with sleeves rolled, grey trousers, lanyard.
7. Woman in her 30s, full figure, navy blouse, grey skirt, tote bag on one shoulder.
8. Man in his 20s, slim, black ball cap, grey tracksuit, white trainers.
9. Woman in her 50s, short hair, grey fleece vest, dark blue shirt, hiking boots.
10. Man in his 50s, average build, light grey rain slicker, round glasses, dark trousers.
11. Woman in her 20s, tall, long dark grey coat, hair in a bun, black boots.
12. Boy about 10, small, white hoodie, grey shorts, white sneakers.

## Race car (row 2, about 38 credits)

> Low-slung race car, fictional make, no badge, no logos, no numbers. Wide body, large wheels, open-wheel style front splitter, white paint with one thin red stripe along the side. Realistic proportions. Plain white background, side view and three-quarter view, even light. No people, no text.

## Traffic bodies (row 3, about 38 credits each)

Common to all four:

> Fictional vehicle, no badge, no logos, no plates, no company names, no text. Plain white background, side view and three-quarter view, even light, no people. Palette: white, cool grey and black, one red accent at most.

- **Pickup truck:** Four-door pickup, open cargo bed, grey metallic paint, black bumpers, realistic ride height.
- **SUV:** Mid-size SUV, five doors, dark grey paint, roof rails, black trim.
- **Hatchback:** Compact five-door hatchback, white paint, dark glass, small wheels, realistic proportions.
- **City bus:** Single-deck city bus, white body, grey lower panel, dark windows, no route numbers, no transit agency name, no advertising.

## After the models come back

Follow the steps in `assets.md` ("Making a new model" for cars, "A new walker for 3 credits" for walkers). A new car body also needs the rows listed in that section.
