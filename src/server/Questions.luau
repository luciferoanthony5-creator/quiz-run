--!strict
-- The question bank. It lives on the server so clients cannot read the answers.
-- Each row: difficulty (1 easy, 2 medium, 3 hard), question, RIGHT answer, three wrong ones.
-- The game shuffles the answers onto the pads.
local ROWS: { { any } } = {
	-- Easy
	{ 1, "How many legs does a spider have?", "8", "6", "10", "12" },
	{ 1, "Which planet do we live on?", "Earth", "Mars", "Venus", "Jupiter" },
	{ 1, "What do bees make?", "Honey", "Milk", "Silk", "Butter" },
	{ 1, "What is 7 + 6?", "13", "12", "14", "15" },
	{ 1, "Which animal is the tallest?", "Giraffe", "Elephant", "Horse", "Camel" },
	{ 1, "What is frozen water called?", "Ice", "Steam", "Fog", "Dew" },
	{ 1, "How many days are in a week?", "7", "5", "6", "8" },
	{ 1, "Which shape has three sides?", "Triangle", "Square", "Pentagon", "Circle" },
	{
		1,
		"What color do you get from blue and yellow paint?",
		"Green",
		"Purple",
		"Orange",
		"Brown",
	},
	{ 1, "Which star is closest to Earth?", "The Sun", "Sirius", "Polaris", "Betelgeuse" },
	{ 1, "What is a baby cat called?", "Kitten", "Puppy", "Cub", "Calf" },
	{ 1, "How many months are in a year?", "12", "10", "11", "13" },
	{ 1, "Which of these can fly?", "Eagle", "Penguin", "Ostrich", "Emu" },
	{ 1, "What is 5 x 5?", "25", "10", "20", "30" },
	{
		1,
		"Which animal is known for its black and white stripes?",
		"Zebra",
		"Lion",
		"Bear",
		"Moose",
	},
	{ 1, "What do you use to see?", "Eyes", "Ears", "Nose", "Elbows" },
	{ 1, "What do caterpillars turn into?", "Butterflies or moths", "Beetles", "Spiders", "Worms" },
	{ 1, "How many wheels does a tricycle have?", "3", "2", "4", "1" },
	{ 1, "Which fruit do raisins come from?", "Grapes", "Plums", "Cherries", "Apples" },
	{ 1, "What is the opposite of hot?", "Cold", "Dry", "Bright", "Loud" },
	{
		1,
		"Which is the largest animal on Earth?",
		"Blue whale",
		"Elephant",
		"Giraffe",
		"Great white shark",
	},
	{ 1, "How many minutes are in an hour?", "60", "30", "90", "100" },
	{ 1, "Which season comes right after winter?", "Spring", "Summer", "Autumn", "Winter again" },
	{ 1, "How many letters are in the English alphabet?", "26", "24", "25", "28" },

	-- Medium
	{ 2, "Which planet is known as the Red Planet?", "Mars", "Venus", "Mercury", "Saturn" },
	{ 2, "What is the capital of France?", "Paris", "Lyon", "Rome", "Madrid" },
	{ 2, "How many continents are there in the seven-continent model?", "7", "5", "6", "8" },
	{
		2,
		"What gas do plants take in to make food?",
		"Carbon dioxide",
		"Oxygen",
		"Helium",
		"Hydrogen",
	},
	{ 2, "What is 12 x 8?", "96", "86", "88", "104" },
	{ 2, "Which is the largest ocean?", "Pacific", "Atlantic", "Indian", "Arctic" },
	{ 2, "How many sides does a hexagon have?", "6", "5", "7", "8" },
	{
		2,
		"Which country is home to the ancient pyramids of Giza?",
		"Egypt",
		"Mexico",
		"Greece",
		"India",
	},
	{ 2, "Which organ pumps blood around the body?", "Heart", "Lungs", "Liver", "Brain" },
	{ 2, "What is the hardest natural mineral?", "Diamond", "Quartz", "Gold", "Marble" },
	{ 2, "What is the capital of Japan?", "Tokyo", "Kyoto", "Osaka", "Seoul" },
	{
		2,
		"Who wrote Romeo and Juliet?",
		"William Shakespeare",
		"Charles Dickens",
		"Jane Austen",
		"Mark Twain",
	},
	{ 2, "Which animal is the fastest on land?", "Cheetah", "Lion", "Greyhound", "Horse" },
	{ 2, "What is half of 150?", "75", "65", "70", "80" },
	{ 2, "Which continent is Brazil in?", "South America", "Africa", "Europe", "Asia" },
	{ 2, "What does a thermometer measure?", "Temperature", "Weight", "Speed", "Distance" },
	{
		2,
		"How many players from one team are on a soccer field at kickoff?",
		"11",
		"9",
		"10",
		"12",
	},
	{
		2,
		"Which planet is the largest in our solar system?",
		"Jupiter",
		"Saturn",
		"Neptune",
		"Earth",
	},
	{ 2, "At what temperature does water freeze?", "0 °C", "10 °C", "32 °C", "100 °C" },
	{ 2, "How many strings does a standard violin have?", "4", "5", "6", "8" },
	{
		2,
		"What is the main language spoken in Mexico?",
		"Spanish",
		"Portuguese",
		"French",
		"English",
	},
	{ 2, "Which of these is a mammal?", "Dolphin", "Shark", "Salmon", "Octopus" },
	{ 2, "How many zeros are in one million?", "6", "5", "7", "9" },
	{
		2,
		"What do you call a scientist who studies weather?",
		"Meteorologist",
		"Geologist",
		"Biologist",
		"Astronomer",
	},
	{
		2,
		"Which country gifted the Statue of Liberty to the USA?",
		"France",
		"Italy",
		"Spain",
		"Germany",
	},
	{ 2, "What is the center of an atom called?", "Nucleus", "Electron", "Shell", "Core" },

	-- Hard
	{ 3, "What is the capital of Australia?", "Canberra", "Sydney", "Melbourne", "Perth" },
	{ 3, "What is the chemical symbol for gold?", "Au", "Ag", "Go", "Gd" },
	{ 3, "How many bones does a typical adult human have?", "206", "186", "226", "300" },
	{
		3,
		"Which planet is the hottest in our solar system?",
		"Venus",
		"Mercury",
		"Mars",
		"Jupiter",
	},
	{ 3, "What is the square root of 196?", "14", "13", "16", "18" },
	{ 3, "In which year did humans first land on the Moon?", "1969", "1959", "1965", "1972" },
	{ 3, "What is the smallest prime number?", "2", "0", "1", "3" },
	{ 3, "Which country has the city of Marrakesh?", "Morocco", "Egypt", "Tunisia", "Turkey" },
	{ 3, "How many hearts does an octopus have?", "3", "1", "2", "4" },
	{ 3, "What is the capital of Canada?", "Ottawa", "Toronto", "Vancouver", "Montreal" },
	{
		3,
		"Who painted the Mona Lisa?",
		"Leonardo da Vinci",
		"Michelangelo",
		"Raphael",
		"Vincent van Gogh",
	},
	{
		3,
		"Which gas makes up most of Earth's air?",
		"Nitrogen",
		"Oxygen",
		"Carbon dioxide",
		"Argon",
	},
	{ 3, "What is 15% of 200?", "30", "15", "25", "35" },
	{ 3, "Which element has the atomic number 1?", "Hydrogen", "Helium", "Oxygen", "Carbon" },
	{ 3, "How many degrees do a triangle's angles add up to?", "180", "90", "270", "360" },
	{
		3,
		"What is the smallest country in the world by area?",
		"Vatican City",
		"Monaco",
		"San Marino",
		"Malta",
	},
	{ 3, "What is the largest organ of the human body?", "Skin", "Liver", "Brain", "Heart" },
	{
		3,
		"Which scientist published the three laws of motion?",
		"Isaac Newton",
		"Albert Einstein",
		"Galileo Galilei",
		"Marie Curie",
	},
	{ 3, "What is 2 to the power of 8?", "256", "64", "128", "512" },
	{ 3, "In computing, how many bits are in a byte?", "8", "4", "10", "16" },
	{ 3, "Which ocean is Madagascar in?", "Indian", "Atlantic", "Pacific", "Arctic" },
	{ 3, "What is a group of lions called?", "Pride", "Pack", "Herd", "Flock" },
	{
		3,
		"What is the capital of New Zealand?",
		"Wellington",
		"Auckland",
		"Christchurch",
		"Hamilton",
	},
	{ 3, "In which year did World War II end?", "1945", "1918", "1939", "1950" },
	{ 3, "Which is the only even number in this list?", "374", "473", "347", "437" },
	{
		3,
		"What do you call a word that reads the same backward?",
		"Palindrome",
		"Synonym",
		"Anagram",
		"Acronym",
	},
}

export type Row = { difficulty: number, prompt: string, choices: { string } }
export type Question = { prompt: string, choices: { string }, answer: number }

local Questions = {}

-- Every question; choices[1] is the right answer.
Questions.All = {} :: { Row }
for _, row in ROWS do
	table.insert(Questions.All, {
		difficulty = row[1],
		prompt = row[2],
		choices = { row[3], row[4], row[5], row[6] },
	})
end

local random = Random.new()
local decks: { [number]: { Row } } = {}

-- Draws a question at the given difficulty with its answers shuffled. Nothing repeats until
-- every question of that difficulty has been asked in this server.
function Questions.draw(difficulty: number): Question
	local deck = decks[difficulty]
	if deck == nil or #deck == 0 then
		deck = {}
		for _, row in Questions.All do
			if row.difficulty == difficulty then
				table.insert(deck, row)
			end
		end
		random:Shuffle(deck)
		decks[difficulty] = deck
	end
	local row = table.remove(deck) :: Row
	local choices = table.clone(row.choices)
	random:Shuffle(choices)
	return {
		prompt = row.prompt,
		choices = choices,
		answer = table.find(choices, row.choices[1]) :: number,
	}
end

return Questions
