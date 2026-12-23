# Leprechauns

- [Leprechauns](#leprechauns)
  - [Racial talent tree](#racial-talent-tree)
  - [Testing](#testing)
  - [AI disclosure](#ai-disclosure)
  - [License](#license)
  - [Changelog](#changelog)

---

This addon for [Tales of Maj'Eyal](https://te4.org/) adds leprechauns as a new race. They are especially lucky and cunning magical halflings.

Stat modifiers: -3 Strength, +1 Constitution, +3 Magic, +3 Cunning, and +10 Luck

## Racial talent tree

- Luck of the Leprechaun - Activate to increase your critical strike chance, defense, and defense against projectiles for a limited time.
- Pot o' Gold - Passively increase Physical, Mental and Spell Saves based on the amount of gold you possess.
- Lucky by Design - Passively increase confusion resistance and improves the contribution of primary stats on infusions and runes. At level 5 you are instantly granted a new inscription slot without needing to spend a category point.
- Too Clever by Half - Activate to remove detrimental effects and heal yourself.

## Testing

See [TESTING.md](TESTING.md) for how the addon is tested and how to run the checks.

## AI disclosure

Sometimes AI assistance is used for code and documentation, but not for art or audio.

## License

The code is licensed under the [GNU GPL v3](LICENSE), the same license as ToME's.

## Changelog

- v1.0.4 Luck of the Leprechaun now gives less defense against projectiles than before, matching its tooltip. Its defense bonus was being counted twice against them.
- v1.0.3 Updated for ToME 1.7.6. Pot o' Gold now really adds to saves; before, it only showed the bonus in its tooltip. Fixed the birth description, which named the halfling's Luck of the Little Folk. Luck of the Leprechaun's critical strike chance now increases with Cunning instead of talent level.
- v1.0.2 Remove the exp penalty because they are not OP.
- v1.0.1 Playtest balance tweaks. Flipped crit chance and defense on Luck of the Leprechaun. Nerfed healing on Too Clever.
- v1.0.0 Initial release
