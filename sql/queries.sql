-- RCB Back-to-Back IPL Titles Analysis: SQL business questions
-- Database: PostgreSQL (ipl). Tables: matches, balls (cleaned in notebooks/rcb_cleaning_eda.ipynb)
-- Era: 'Before' = 2008-2024, 'Title era' = 2025-2026

-- Q1. RCB win % by season (no-results excluded)
SELECT season,
       COUNT(*) AS played,
       SUM(CASE WHEN final_winner = 'Royal Challengers Bengaluru' THEN 1 ELSE 0 END) AS won,
       ROUND(100.0 * SUM(CASE WHEN final_winner = 'Royal Challengers Bengaluru' THEN 1 ELSE 0 END)
             / COUNT(*), 1) AS win_pct
FROM matches
WHERE 'Royal Challengers Bengaluru' IN (team1, team2)
  AND NOT is_no_result
GROUP BY season
ORDER BY season;
-- Answer: From 2008–2024 RCB won 123 of 252 matches (48.8%), never above 62.5% in a season (2011).
--         In the title era they won 22 of 31 (71.0%): 73.3% in 2025 is their best season ever and
--         68.8% in 2026 their second best. The titles came with sustained league dominance,
--         not just a good playoff run.

-- Q2. RCB win % batting first vs chasing, by era
WITH first_bat AS (
    SELECT DISTINCT match_id, batting_team AS bat_first_team
    FROM balls WHERE innings = 1
)
SELECT m.era,
       CASE WHEN f.bat_first_team = 'Royal Challengers Bengaluru' THEN 'Batting first' ELSE 'Chasing' END AS rcb_role,
       COUNT(*) AS played,
       SUM(CASE WHEN m.final_winner = 'Royal Challengers Bengaluru' THEN 1 ELSE 0 END) AS won,
       ROUND(100.0 * SUM(CASE WHEN m.final_winner = 'Royal Challengers Bengaluru' THEN 1 ELSE 0 END) / COUNT(*), 1) AS win_pct
FROM matches m
JOIN first_bat f ON f.match_id = m.match_number
WHERE 'Royal Challengers Bengaluru' IN (m.team1, m.team2) AND NOT m.is_no_result
GROUP BY m.era, rcb_role
ORDER BY m.era, rcb_role;
-- Answer: Before 2025, RCB won 45.3% batting first (58/128) and 52.4% chasing (65/124).
--         In the title era: 60.0% batting first (9/15) and 81.3% chasing (13/16).
--         RCB improved in both roles, but chasing became a real strength, winning 13 of 16.
--         Caveat: only 15–16 matches per role in the title era. 

-- Q3. RCB batting run rate by phase vs league average, by era
WITH phase_rates AS (
    SELECT era, phase,
           ROUND(SUM(CASE WHEN batting_team = 'Royal Challengers Bengaluru' THEN total_run ELSE 0 END) * 6.0
                 / SUM(CASE WHEN batting_team = 'Royal Challengers Bengaluru' AND is_legal_ball THEN 1 ELSE 0 END), 2) AS rcb_run_rate,
           ROUND(SUM(total_run) * 6.0 / SUM(CASE WHEN is_legal_ball THEN 1 ELSE 0 END), 2) AS league_run_rate
    FROM balls
    GROUP BY era, phase
)
SELECT *, ROUND(rcb_run_rate - league_run_rate, 2) AS rcb_vs_league
FROM phase_rates
ORDER BY era, CASE phase WHEN 'Powerplay' THEN 1 WHEN 'Middle' THEN 2 ELSE 3 END;
-- Answer: Before 2025, RCB batted below the league average in the powerplay (-0.14 runs/over),
--         about average in the middle overs (+0.09) and above it at the death (+0.57).
--         In the title era they were above the league in every phase: +0.26 powerplay,
--         +0.30 middle, +0.64 death. The batting improved, but by modest margins
--         (biggest gain: powerplay, from -0.14 to +0.26). 

-- Q4. RCB bowling economy by phase vs league average, by era (negative rcb_vs_league = RCB better)
WITH phase_econ AS (
    SELECT era, phase,
           ROUND(SUM(CASE WHEN bowling_team = 'Royal Challengers Bengaluru' THEN bowler_runs ELSE 0 END) * 6.0
                 / SUM(CASE WHEN bowling_team = 'Royal Challengers Bengaluru' AND is_legal_ball THEN 1 ELSE 0 END), 2) AS rcb_economy,
           ROUND(SUM(bowler_runs) * 6.0 / SUM(CASE WHEN is_legal_ball THEN 1 ELSE 0 END), 2) AS league_economy
    FROM balls
    GROUP BY era, phase
)
SELECT *, ROUND(rcb_economy - league_economy, 2) AS rcb_vs_league
FROM phase_econ
ORDER BY era, CASE phase WHEN 'Powerplay' THEN 1 WHEN 'Middle' THEN 2 ELSE 3 END;
-- Answer: Before 2025, RCB conceded more than the league average in every phase
--         (+0.09 powerplay, +0.13 middle, +0.24 death). In the title era they conceded
--         less than the league in every phase (-0.80 powerplay, -0.10 middle, -0.39 death).
--         Raw economy rose (e.g. powerplay 7.77 -> 8.90) because scoring rose across the IPL,
--         but relative to the league RCB's bowling went from below average to above average.
--         The biggest swing was the powerplay: from 0.09 worse to 0.80 better than the league.

-- Q5a. Top 10 RCB run-scorers in the title era (2025-26)
SELECT RANK() OVER (ORDER BY SUM(batsman_run) DESC) AS rnk,
       batter,
       SUM(batsman_run) AS runs,
       SUM(CASE WHEN ball_faced THEN 1 ELSE 0 END) AS balls_faced,
       ROUND(100.0 * SUM(batsman_run) / SUM(CASE WHEN ball_faced THEN 1 ELSE 0 END), 1) AS strike_rate
FROM balls
WHERE batting_team = 'Royal Challengers Bengaluru' AND era = 'Title era'
GROUP BY batter
ORDER BY rnk
LIMIT 10;
-- Answer: Kohli led with 1,332 runs (SR 154.7), but the next four all scored faster:
--         Patidar 813 (SR 170.4), Padikkal 711 (162.0), Salt 605 (173.4), David 492 (187.1).
--         Kohli anchored the innings while the players around him scored at 160-187,
--         so the runs were spread across a deep batting order. 

-- Q5b. Top 10 RCB wicket-takers in the title era (run outs / retirements not credited to bowler)
SELECT RANK() OVER (ORDER BY SUM(CASE WHEN is_wicket_delivery = 1
                                       AND kind NOT IN ('run out', 'retired hurt', 'retired out', 'obstructing the field')
                                      THEN 1 ELSE 0 END) DESC) AS rnk,
       bowler,
       SUM(CASE WHEN is_wicket_delivery = 1
                 AND kind NOT IN ('run out', 'retired hurt', 'retired out', 'obstructing the field')
                THEN 1 ELSE 0 END) AS wickets,
       ROUND(SUM(bowler_runs) * 6.0 / SUM(CASE WHEN is_legal_ball THEN 1 ELSE 0 END), 2) AS economy
FROM balls
WHERE bowling_team = 'Royal Challengers Bengaluru' AND era = 'Title era'
GROUP BY bowler
ORDER BY rnk
LIMIT 10;
-- Answer: Bhuvneshwar Kumar led with 45 wickets (econ 8.56), followed by Hazlewood 37 (9.21)
--         and Krunal Pandya 31 (8.33, the best economy among regular bowlers).
--         The top three took 113 wickets, and Kumar and Pandya both conceded well under the
--         league phase averages from Q4 (9.08-10.75 runs/over). Two experienced, economical
--         bowlers plus Hazlewood's wicket-taking gave RCB a reliable attack.

-- Q6. Kohli's share of RCB bat runs by season
SELECT season,
       SUM(batsman_run) AS rcb_bat_runs,
       SUM(CASE WHEN batter = 'V Kohli' THEN batsman_run ELSE 0 END) AS kohli_runs,
       ROUND(100.0 * SUM(CASE WHEN batter = 'V Kohli' THEN batsman_run ELSE 0 END) / SUM(batsman_run), 1) AS kohli_share_pct
FROM balls
WHERE batting_team = 'Royal Challengers Bengaluru'
GROUP BY season
ORDER BY season;
-- Answer: Kohli scored 25.9% of RCB's bat runs in 2025 and 23.2% in 2026, about the same as
--         2023-24 (26.7%, 26.6%) and well below his 34.0% peak in 2016. In 2026 RCB scored
--         2,914 bat runs, their most in any season, while Kohli's share fell.
--         The titles did not depend more heavily on Kohli; the rest of the batting contributed more.

-- Q7. RCB home (Chinnaswamy) vs away record, by era
SELECT era,
       CASE WHEN venue = 'M Chinnaswamy Stadium' THEN 'Home (Chinnaswamy)' ELSE 'Away / neutral' END AS ground,
       COUNT(*) AS played,
       SUM(CASE WHEN final_winner = 'Royal Challengers Bengaluru' THEN 1 ELSE 0 END) AS won,
       ROUND(100.0 * SUM(CASE WHEN final_winner = 'Royal Challengers Bengaluru' THEN 1 ELSE 0 END) / COUNT(*), 1) AS win_pct
FROM matches
WHERE 'Royal Challengers Bengaluru' IN (team1, team2) AND NOT is_no_result
GROUP BY era, ground
ORDER BY era, ground;
-- Answer: Before 2025, RCB won 50.6% at Chinnaswamy (44/87) and 47.9% away (79/165).
--         In the title era: 60.0% at home (6/10) but 76.2% away (16/21).
--         The jump came mostly from away form (+28 points vs +9 at home).
--         Caveats: only 10 home games in the title era, and seasons played at neutral
--         venues (e.g. 2020 in the UAE) count as "away" here.

-- Q8. Close matches: ties, defended by <=10 runs, or chased in the final over
WITH innings_totals AS (
    SELECT match_id, innings, batting_team,
           SUM(total_run) AS runs,
           MAX(overs) AS last_over
    FROM balls
    GROUP BY match_id, innings, batting_team
),
match_summary AS (
    SELECT m.match_number, m.era, m.final_winner, m.is_tie,
           i1.batting_team AS bat_first, i1.runs AS first_runs,
           i2.runs AS second_runs, i2.last_over AS chase_last_over
    FROM matches m
    JOIN innings_totals i1 ON i1.match_id = m.match_number AND i1.innings = 1
    JOIN innings_totals i2 ON i2.match_id = m.match_number AND i2.innings = 2
    WHERE 'Royal Challengers Bengaluru' IN (m.team1, m.team2) AND NOT m.is_no_result
),
flagged AS (
    SELECT *,
           CASE WHEN is_tie THEN TRUE
                WHEN final_winner = bat_first AND first_runs - second_runs <= 10 THEN TRUE
                WHEN final_winner <> bat_first AND chase_last_over = 19 THEN TRUE
                ELSE FALSE END AS is_close
    FROM match_summary
)
SELECT era,
       SUM(CASE WHEN is_close THEN 1 ELSE 0 END) AS close_matches,
       SUM(CASE WHEN is_close AND final_winner = 'Royal Challengers Bengaluru' THEN 1 ELSE 0 END) AS close_wins,
       ROUND(100.0 * SUM(CASE WHEN is_close AND final_winner = 'Royal Challengers Bengaluru' THEN 1 ELSE 0 END)
             / NULLIF(SUM(CASE WHEN is_close THEN 1 ELSE 0 END), 0), 1) AS close_win_pct
FROM flagged
GROUP BY era
ORDER BY era;
-- Answer: Before 2025, 81 of 252 RCB matches were close (32%) and RCB won 40 (49.4%).
--         In the title era only 6 of 31 were close (19%), and RCB won 4 (66.7%).
--         RCB rarely needed to win tight finishes; they won most games comfortably.
--         Caveat: 6 close matches is too small to call RCB better under pressure.

-- Q9a. Best RCB death-over batters, title era (min 30 balls faced)
SELECT batter,
       SUM(batsman_run) AS death_runs,
       SUM(CASE WHEN ball_faced THEN 1 ELSE 0 END) AS death_balls,
       ROUND(100.0 * SUM(batsman_run) / SUM(CASE WHEN ball_faced THEN 1 ELSE 0 END), 1) AS death_strike_rate
FROM balls
WHERE batting_team = 'Royal Challengers Bengaluru' AND era = 'Title era' AND phase = 'Death'
GROUP BY batter
HAVING SUM(CASE WHEN ball_faced THEN 1 ELSE 0 END) >= 30
ORDER BY death_strike_rate DESC;
-- Answer: Three RCB batters struck above 200 in the death overs in 2025-26: Patidar 207.4
--         (94 balls), Kohli 203.9 (51 balls) and Tim David 202.0. David faced the most
--         death balls (150) and scored 303 runs, making him the main finisher.
--         Jitesh Sharma (174.8 over 123 balls) was the second regular finisher. 

-- Q9b. Best RCB death-over bowlers, title era (min 30 legal balls)
SELECT bowler,
       SUM(CASE WHEN is_legal_ball THEN 1 ELSE 0 END) AS death_balls,
       ROUND(SUM(bowler_runs) * 6.0 / SUM(CASE WHEN is_legal_ball THEN 1 ELSE 0 END), 2) AS death_economy,
       ROUND(100.0 * SUM(CASE WHEN is_legal_ball AND total_run = 0 THEN 1 ELSE 0 END)
             / SUM(CASE WHEN is_legal_ball THEN 1 ELSE 0 END), 1) AS dot_ball_pct
FROM balls
WHERE bowling_team = 'Royal Challengers Bengaluru' AND era = 'Title era' AND phase = 'Death'
GROUP BY bowler
HAVING SUM(CASE WHEN is_legal_ball THEN 1 ELSE 0 END) >= 30
ORDER BY death_economy;
-- Answer: The league death-over economy in 2025-26 was 10.75 (Q4). Four RCB bowlers beat it:
--         Suyash Sharma 7.93 (59 balls), Rasikh Salam 9.78, Bhuvneshwar Kumar 9.88 and
--         Hazlewood 10.35. Kumar bowled the most death balls (252, i.e. 42 overs) and still
--         kept it under 10. Dayal, Pandya and Shepherd conceded 12.00-13.44 at the death. 

-- Q10. Exceptions and data-quality checks (audit view)
SELECT 'No-result matches' AS check_name, COUNT(*) AS cnt FROM matches WHERE is_no_result
UNION ALL
SELECT 'Tied matches (decided by super over)', COUNT(*) FROM matches WHERE is_tie
UNION ALL
SELECT 'RCB no-results', COUNT(*) FROM matches WHERE is_no_result AND 'Royal Challengers Bengaluru' IN (team1, team2)
UNION ALL
SELECT 'RCB ties', COUNT(*) FROM matches WHERE is_tie AND 'Royal Challengers Bengaluru' IN (team1, team2)
UNION ALL
SELECT 'Matches with blank city', COUNT(*) FROM matches WHERE city IS NULL
UNION ALL
SELECT 'Matches with no ball-by-ball rows', COUNT(*) FROM matches m
       WHERE NOT EXISTS (SELECT 1 FROM balls b WHERE b.match_id = m.match_number);
-- Answer: Across 1,243 matches: 9 no-results and 16 ties decided by super over; RCB had
--         3 of each. 51 matches have a blank city (venue is always filled, so analysis used venue).
--         Every match has ball-by-ball data. Limitation: the dataset has no flag for
--         rain-shortened (DLS) matches, so those could not be separated out.