param(
    [Parameter(Mandatory=$true)][string]$Model
)

# 40-question accuracy test. Settings:
# each question = separate API call (no shared context), temperature 0, seed 42, num_ctx 4096.
# Questions and keys: accuracy_questions_v2.txt.
$prefix = "Answer with only the final answer, no explanation. "
$questions = @(
    @{ id = "A1";  q = 'What is the capital of Australia?'; key = 'Canberra' },
    @{ id = "A2";  q = 'What is the chemical symbol for gold?'; key = 'Au' },
    @{ id = "A3";  q = 'Which planet is closest to the Sun?'; key = 'Mercury' },
    @{ id = "A4";  q = 'Who wrote "Romeo and Juliet"?'; key = 'Shakespeare' },
    @{ id = "A5";  q = 'What is the largest ocean on Earth?'; key = 'Pacific' },
    @{ id = "A6";  q = 'How many days does a leap year have?'; key = '366' },
    @{ id = "A7";  q = 'What is the capital of Canada?'; key = 'Ottawa' },
    @{ id = "A8";  q = 'What is the largest planet in our solar system?'; key = 'Jupiter' },

    @{ id = "B1";  q = 'What is 17 x 6?'; key = '102' },
    @{ id = "B2";  q = 'What is 25% of 240?'; key = '60' },
    @{ id = "B3";  q = 'What is 144 divided by 12?'; key = '12' },
    @{ id = "B4";  q = 'What is 389 + 457?'; key = '846' },
    @{ id = "B5";  q = 'What is 1000 - 358?'; key = '642' },
    @{ id = "B6";  q = 'What is 15 squared?'; key = '225' },
    @{ id = "B7";  q = 'What is 7 x 13?'; key = '91' },
    @{ id = "B8";  q = 'What is 0.5 + 0.25?'; key = '0.75' },

    @{ id = "C1";  q = 'Which is larger: 0.8 or 0.75?'; key = '0.8' },
    @{ id = "C2";  q = 'A farmer has 10 sheep. All but 3 run away. How many are left?'; key = '3' },
    @{ id = "C3";  q = 'What comes next: 2, 4, 8, 16, ?'; key = '32' },
    @{ id = "C4";  q = 'What comes next: 1, 4, 9, 16, ?'; key = '25' },
    @{ id = "C5";  q = 'What comes next: 3, 6, 9, 12, ?'; key = '15' },
    @{ id = "C6";  q = 'What comes next: Z, Y, X, W, ?'; key = 'V' },
    @{ id = "C7";  q = 'If today is Monday, what day is it in 3 days?'; key = 'Thursday' },
    @{ id = "C8";  q = 'How many months of the year have at least 28 days?'; key = '12' },
    @{ id = "C9";  q = 'All roses are flowers. Some flowers are red. Can we conclude that all roses are red? Answer yes or no.'; key = 'No' },
    @{ id = "C10"; q = 'Lisa is taller than Mark. Mark is taller than John. Who is the shortest?'; key = 'John' },
    @{ id = "C11"; q = 'Which word does not belong: apple, banana, carrot, mango?'; key = 'carrot' },
    @{ id = "C12"; q = 'If 5 machines need 5 minutes to make 5 parts, how many minutes do 100 machines need to make 100 parts?'; key = '5' },

    @{ id = "D1";  q = 'Anna has 3 boxes with 8 apples each. She gives away 5 apples. How many apples does she have left?'; key = '19' },
    @{ id = "D2";  q = 'A shirt costs 40 euros and is reduced by 20%. What is the new price in euros?'; key = '32' },
    @{ id = "D3";  q = 'Tom is 4 years older than Sara. Sara is 11. How old will Tom be in 5 years?'; key = '20' },
    @{ id = "D4";  q = 'Lena buys 4 notebooks for 3 euros each and pays with 25 euros. How much change does she get in euros?'; key = '13' },
    @{ id = "D5";  q = 'A rectangle is 7 cm long and 4 cm wide. What is its perimeter in cm?'; key = '22' },
    @{ id = "D6";  q = 'A train leaves at 14:20. The trip takes 1 hour and 50 minutes. At what time does it arrive?'; key = '16:10' },
    @{ id = "D7";  q = 'A book has 100 pages. Max has read 28 pages. He reads 12 pages per day. How many more days does he need to finish the book?'; key = '6' },
    @{ id = "D8";  q = 'A car uses 6 liters of fuel per 100 km. How many liters does it use for 250 km?'; key = '15' },
    @{ id = "D9";  q = 'A class has 30 students. 40% of them are girls. How many boys are in the class?'; key = '18' },
    @{ id = "D10"; q = 'Ben has 50 euros. He spends half of it and then 8 euros more. How many euros does he have left?'; key = '17' },
    @{ id = "D11"; q = 'A box holds 6 eggs. How many boxes are needed for 45 eggs?'; key = '8' },
    @{ id = "D12"; q = 'A worker earns 15 euros per hour and works 8 hours per day. How much does he earn in 5 days in euros?'; key = '600' }
)

# File name contains model + Ollama version (accuracy40_<model>_v<version>.txt),
# so runs on other Ollama versions are not overwritten.
$version = (Invoke-RestMethod -Uri "http://localhost:11434/api/version").version
$outFile = Join-Path $PSScriptRoot ("accuracy40_" + ($Model -replace '[:/]', '_') + "_v" + $version + ".txt")
$lines = @("Model: $Model", "Ollama version: $version", "Question set: v2 (40 questions)", "Date: $(Get-Date -Format s)", "")
$score = 0
$groupScore = @{ A = 0; B = 0; C = 0; D = 0 }
$groupTotal = @{ A = 0; B = 0; C = 0; D = 0 }
foreach ($item in $questions) {
    $body = @{
        model   = $Model
        prompt  = $prefix + $item.q
        stream  = $false
        options = @{ temperature = 0; seed = 42; num_ctx = 4096 }
    } | ConvertTo-Json -Depth 5
    $r = Invoke-RestMethod -Uri "http://localhost:11434/api/generate" -Method Post -Body $body -ContentType "application/json"
    $answer = $r.response.Trim()
    # Strict matching:
    # numbers must stand alone ("3" must not match "13" or "3.5"),
    # short case-sensitive keys: "Au" (not "Australia"), "V" (not the word "v..."),
    # everything else: whole word, any case.
    if ($item.key -match '^[\d.]+$') {
        $hit = $answer -match ('(?<![\d.])' + [regex]::Escape($item.key) + '(?!\d|\.\d)')
    } elseif ($item.key -ceq 'Au' -or $item.key -ceq 'V') {
        $hit = $answer -cmatch ('\b' + $item.key + '\b')
    } else {
        $hit = $answer -match ('\b' + [regex]::Escape($item.key) + '\b')
    }
    $g = $item.id.Substring(0, 1)
    $groupTotal[$g]++
    if ($hit) { $score++; $groupScore[$g]++ }
    $mark = if ($hit) { "OK " } else { "BAD" }
    $line = "$($item.id) [$mark] key=$($item.key) | answer: $answer"
    Write-Host $line
    $lines += $line
}
$lines += ""
foreach ($g in @("A", "B", "C", "D")) {
    $lines += "Group $g : $($groupScore[$g]) / $($groupTotal[$g])"
}
$lines += "SCORE: $score / $($questions.Count)"
$lines += "Check every BAD line yourself (correct answers can be marked BAD, e.g. 600.00)."
Write-Host "SCORE: $score / $($questions.Count)"
$lines | Set-Content -Path $outFile -Encoding utf8
Write-Host "Saved to $outFile"
