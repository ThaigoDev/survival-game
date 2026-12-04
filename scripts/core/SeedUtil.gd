class_name SeedUtil
## Conversão de texto em Seed. Números são usados diretamente; qualquer outro
## texto (ex.: "ilha do tesouro") vira um número estável via hash.

const MAX_SEED := 2147483646


static func parse(text: String) -> int:
	var t := text.strip_edges()
	if t.is_empty():
		return random_seed()
	if t.is_valid_int():
		return absi(t.to_int()) % MAX_SEED
	return absi(t.hash()) % MAX_SEED


static func random_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(1, MAX_SEED)
