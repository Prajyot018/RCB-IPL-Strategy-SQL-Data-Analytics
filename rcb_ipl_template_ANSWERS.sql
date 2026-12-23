/* =====================================================================
   RCB IPL STRATEGY — STUDENT ANSWER TEMPLATE
   ===================================================================== */

USE IPL;

/* =====================================================================
   OBJECTIVE QUESTIONS
   ===================================================================== */

-- O1.
-- List the different dtypes of columns in table "ball_by_ball" (using
-- information schema)

SELECT COLUMN_NAME, DATA_TYPE, IS_NULLABLE, COLUMN_KEY
FROM   information_schema.COLUMNS
WHERE  TABLE_SCHEMA = 'ipl'
  AND  LOWER(TABLE_NAME) = 'ball_by_ball'
ORDER  BY ORDINAL_POSITION;

-- O2.
-- What is the total number of runs scored in 1st season by RCB (bonus: also
-- include the extra runs using the extra runs table)

SELECT SUM(COALESCE(b.Runs_Scored, 0))                       AS bat_runs,
       SUM(COALESCE(e.Extra_Runs, 0))                         AS extra_runs,
       SUM(COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)) AS total_with_extras
FROM   Ball_by_Ball b
JOIN Matches m ON m.Match_Id = b.Match_Id
LEFT JOIN Extra_Runs e ON (e.Match_Id, e.Over_Id, e.Ball_Id, e.Innings_No) = (b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No)
WHERE  b.Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
  AND  b.Innings_No <= 2
  AND  m.Season_Id = (SELECT MIN(Season_Id) FROM Matches);

-- O3.
-- How many players were more than the age of 25 during season 2014?

SELECT COUNT(DISTINCT p.Player_Id) AS players_over_25_in_2014
FROM   Player_Match pm
JOIN   Matches m ON m.Match_Id  = pm.Match_Id
JOIN   Season  s ON s.Season_Id = m.Season_Id
JOIN   Player  p ON p.Player_Id = pm.Player_Id
WHERE  s.Season_Year = 2014
  AND  TIMESTAMPDIFF(YEAR, p.DOB,
         (SELECT MIN(m2.Match_Date) FROM Matches m2
          JOIN Season s2 ON s2.Season_Id = m2.Season_Id
          WHERE s2.Season_Year = 2014)) > 25;
-- O4.
-- How many matches did RCB win in 2013?

SELECT COUNT(*) AS rcb_wins_2013
FROM   Matches m
JOIN   Season  s ON s.Season_Id = m.Season_Id
WHERE  s.Season_Year = 2013
  AND  m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore');

-- O5.
-- List the top 10 players according to their strike rate in the last 4
-- seasons

SELECT p.Player_Name,
       SUM(COALESCE(b.Runs_Scored, 0))                          AS runs,
       SUM(CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END)     AS balls_faced,
       ROUND(100.0 * SUM(COALESCE(b.Runs_Scored, 0))
             / SUM(CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END), 2) AS strike_rate
FROM   Ball_by_Ball b
JOIN Matches m ON m.Match_Id = b.Match_Id
LEFT JOIN Extra_Runs e ON (e.Match_Id, e.Over_Id, e.Ball_Id, e.Innings_No) = (b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No)
JOIN   Player p ON p.Player_Id = b.Striker
WHERE  b.Innings_No <= 2
  AND  m.Season_Id > (SELECT MAX(Season_Id) FROM Matches) - 4
GROUP  BY p.Player_Id, p.Player_Name
HAVING balls_faced >= 100
ORDER  BY strike_rate DESC
LIMIT  10;

-- O6.
-- What are the average runs scored by each batsman considering all the
-- seasons?

SELECT p.Player_Name,
       SUM(COALESCE(b.Runs_Scored, 0))                       AS total_runs,
       COUNT(DISTINCT b.Match_Id)                            AS matches,
       ROUND(SUM(COALESCE(b.Runs_Scored, 0)) / COUNT(DISTINCT b.Match_Id), 2) AS avg_runs_per_match
FROM   Ball_by_Ball b
JOIN Matches m ON m.Match_Id = b.Match_Id
LEFT JOIN Extra_Runs e ON (e.Match_Id, e.Over_Id, e.Ball_Id, e.Innings_No) = (b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No)
JOIN   Player p ON p.Player_Id = b.Striker
WHERE  b.Innings_No <= 2
GROUP  BY p.Player_Id, p.Player_Name
HAVING SUM(CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END) >= 1
ORDER  BY avg_runs_per_match DESC;


-- O7.
-- What are the average wickets taken by each bowler considering all the
-- seasons?

SELECT p.Player_Name,
       COUNT(w.Match_Id)                                    AS total_wickets,
       COUNT(DISTINCT b.Match_Id)                           AS matches,
       ROUND(COUNT(w.Match_Id) / COUNT(DISTINCT b.Match_Id), 2) AS avg_wickets_per_match
FROM   Ball_by_Ball b
LEFT JOIN Wicket_Taken w ON (w.Match_Id, w.Over_Id, w.Ball_Id, w.Innings_No) = (b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No)
                        AND w.Kind_Out NOT IN (3, 5, 9)
JOIN   Player p ON p.Player_Id = b.Bowler
WHERE  b.Innings_No <= 2
GROUP  BY p.Player_Id, p.Player_Name
ORDER  BY avg_wickets_per_match DESC;

-- O8.
-- List all the players who have average runs scored greater than the overall
-- average and who have taken wickets greater than the overall average

WITH bat AS (
    SELECT Striker AS Player_Id,
           SUM(COALESCE(Runs_Scored, 0)) / COUNT(DISTINCT Match_Id) AS avg_runs
    FROM   Ball_by_Ball WHERE Innings_No <= 2 GROUP BY Striker
),
bowl AS (
    SELECT b.Bowler AS Player_Id,
           COUNT(w.Match_Id) / COUNT(DISTINCT b.Match_Id) AS avg_wkts
    FROM   Ball_by_Ball b
LEFT JOIN Wicket_Taken w ON (w.Match_Id, w.Over_Id, w.Ball_Id, w.Innings_No) = (b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No)
                        AND w.Kind_Out NOT IN (3, 5, 9)
    WHERE  b.Innings_No <= 2 GROUP BY b.Bowler
)
SELECT p.Player_Name, ROUND(bat.avg_runs, 2) AS avg_runs, ROUND(bowl.avg_wkts, 2) AS avg_wkts
FROM   bat
JOIN   bowl ON bowl.Player_Id = bat.Player_Id
JOIN   Player p ON p.Player_Id = bat.Player_Id
WHERE  bat.avg_runs  > (SELECT AVG(avg_runs) FROM bat)
  AND  bowl.avg_wkts > (SELECT AVG(avg_wkts) FROM bowl)
ORDER  BY bat.avg_runs DESC;

-- O9.
-- Create a table rcb_record table that shows the wins and losses of RCB in an
-- individual venue.


DROP TABLE IF EXISTS rcb_record;

CREATE TABLE rcb_record AS
SELECT v.Venue_Id, v.Venue_Name,
       SUM(CASE WHEN m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN 1 ELSE 0 END) AS wins,
       SUM(CASE WHEN m.Match_Winner IS NOT NULL
                 AND m.Match_Winner <> (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN 1 ELSE 0 END) AS losses
FROM   Matches m
JOIN   Venue v ON v.Venue_Id = m.Venue_Id
WHERE  (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') IN (m.Team_1, m.Team_2)
GROUP  BY v.Venue_Id, v.Venue_Name;

	

-- O10.
-- What is the impact of bowling style on wickets taken?

SELECT bs.Bowling_skill                                  AS bowling_style,
       COUNT(*)                                          AS total_wickets,
       COUNT(DISTINCT b.Bowler)                          AS num_bowlers,
       ROUND(COUNT(*) / COUNT(DISTINCT b.Bowler), 2)     AS wickets_per_bowler
FROM   Ball_by_Ball b
JOIN Wicket_Taken w ON (w.Match_Id, w.Over_Id, w.Ball_Id, w.Innings_No) = (b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No)
                    AND w.Kind_Out NOT IN (3, 5, 9)
JOIN   Player p ON p.Player_Id = b.Bowler
JOIN   Bowling_Style bs ON bs.Bowling_Id = p.Bowling_skill
WHERE  b.Innings_No <= 2
GROUP  BY bs.Bowling_Id, bs.Bowling_skill
ORDER  BY total_wickets DESC;

-- O11.
-- Write the SQL query to provide a status of whether the performance of the
-- team is better than the previous year's performance on the basis of the
-- number of runs scored by the team in the season and the number of
-- wickets taken

WITH runs AS (
    SELECT s.Season_Year,
           SUM(COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)) AS runs
    FROM   Ball_by_Ball b
JOIN Matches m ON m.Match_Id = b.Match_Id
LEFT JOIN Extra_Runs e ON (e.Match_Id, e.Over_Id, e.Ball_Id, e.Innings_No) = (b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No)
    JOIN   Season s ON s.Season_Id = m.Season_Id
    WHERE  b.Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') AND b.Innings_No <= 2
    GROUP  BY s.Season_Year
),
wkts AS (
    SELECT s.Season_Year, COUNT(*) AS wkts
    FROM   Ball_by_Ball b
    JOIN Wicket_Taken w ON (w.Match_Id, w.Over_Id, w.Ball_Id, w.Innings_No) = (b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No)
                    AND w.Kind_Out NOT IN (3, 5, 9)
    JOIN   Matches m ON m.Match_Id = b.Match_Id
    JOIN   Season  s ON s.Season_Id = m.Season_Id
    WHERE  b.Team_Bowling = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') AND b.Innings_No <= 2
    GROUP  BY s.Season_Year
),
cmp AS (
    SELECT r.Season_Year, r.runs, w.wkts,
           r.runs - LAG(r.runs) OVER (ORDER BY r.Season_Year) AS runs_vs_prev,
           w.wkts - LAG(w.wkts) OVER (ORDER BY r.Season_Year) AS wkts_vs_prev
    FROM   runs r JOIN wkts w ON w.Season_Year = r.Season_Year
)
SELECT Season_Year, runs, wkts, runs_vs_prev, wkts_vs_prev,
       CASE WHEN runs_vs_prev IS NULL                    THEN 'First season - no comparison'
            WHEN runs_vs_prev > 0 AND wkts_vs_prev > 0   THEN 'Better'
            WHEN runs_vs_prev < 0 AND wkts_vs_prev < 0   THEN 'Worse'
            ELSE 'Mixed' END AS performance_status
FROM   cmp
ORDER  BY Season_Year;

-- O12.
-- Can you derive more KPIs for the team strategy?

SELECT s.Season_Year,
       COUNT(*)                                             AS played,
       SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore'))                          AS wins,
       ROUND(100.0 * SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) / COUNT(*), 1) AS win_pct
FROM   Matches m
JOIN   Season s ON s.Season_Id = m.Season_Id
WHERE  (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') IN (m.Team_1, m.Team_2)
GROUP  BY s.Season_Year
ORDER  BY s.Season_Year;

-- (b) Boundary reliance - % of RCB runs from 4s and 6s
SELECT ROUND(100.0 * SUM(CASE WHEN b.Runs_Scored IN (4, 6) THEN b.Runs_Scored ELSE 0 END)
       / SUM(COALESCE(b.Runs_Scored, 0)), 1) AS pct_runs_from_boundaries
FROM   Ball_by_Ball b
WHERE  b.Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
  AND  b.Innings_No <= 2;

-- (c) Top 5 RCB run-scorers
SELECT p.Player_Name, SUM(COALESCE(b.Runs_Scored, 0)) AS runs
FROM   Ball_by_Ball b
JOIN   Player p ON p.Player_Id = b.Striker
WHERE  b.Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
  AND  b.Innings_No <= 2
GROUP  BY p.Player_Id, p.Player_Name
ORDER  BY runs DESC
LIMIT  5;

-- O13.
-- Using SQL, write a query to find out the average wickets taken by each
-- bowler in each venue. Also, rank bowlers within each venue based on their
-- average wickets.

WITH venue_bowler AS (
    SELECT m.Venue_Id, b.Bowler,
           COUNT(DISTINCT b.Match_Id) AS matches_bowled,
           COUNT(w.Match_Id)          AS wickets
    FROM   Ball_by_Ball b JOIN Matches m ON m.Match_Id = b.Match_Id
LEFT JOIN Wicket_Taken w ON (w.Match_Id, w.Over_Id, w.Ball_Id, w.Innings_No) = (b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No)
                        AND w.Kind_Out NOT IN (3, 5, 9)
    WHERE  b.Innings_No <= 2
    GROUP  BY m.Venue_Id, b.Bowler
)
SELECT ve.Venue_Name, p.Player_Name, vb.wickets,
       ROUND(vb.wickets / vb.matches_bowled, 2) AS avg_wickets,
       RANK() OVER (PARTITION BY vb.Venue_Id
                    ORDER BY vb.wickets / vb.matches_bowled DESC) AS venue_rank
FROM   venue_bowler vb
JOIN   Venue  ve ON ve.Venue_Id  = vb.Venue_Id
JOIN   Player p  ON p.Player_Id  = vb.Bowler
ORDER  BY ve.Venue_Name, venue_rank, p.Player_Name;

-- O14.
-- Which of the given players have consistently performed well in past
-- seasons? (will you use any visualization to solve the problem)

WITH season_runs AS (
    SELECT b.Striker AS Player_Id, m.Season_Id,
           SUM(COALESCE(b.Runs_Scored, 0)) AS runs
    FROM   Ball_by_Ball b
    JOIN   Matches m ON m.Match_Id = b.Match_Id
    WHERE  b.Innings_No <= 2
    GROUP  BY b.Striker, m.Season_Id
)
SELECT p.Player_Name,
       COUNT(*)                        AS seasons_played,
       ROUND(AVG(sr.runs), 1)          AS avg_runs_per_season,
       MIN(sr.runs)                    AS worst_season,
       MAX(sr.runs)                    AS best_season,
       ROUND(STDDEV_POP(sr.runs), 1)   AS runs_stddev
FROM   season_runs sr
JOIN   Player p ON p.Player_Id = sr.Player_Id
GROUP  BY p.Player_Id, p.Player_Name
HAVING COUNT(*) = 4                     -- batted in all 4 available seasons
ORDER  BY avg_runs_per_season DESC;

-- O15.
-- Are there players whose performance is more suited to specific venues or
-- conditions? (how would you present this using charts?)

SELECT p.Player_Name, ve.Venue_Name,
       SUM(COALESCE(b.Runs_Scored, 0))                          AS runs,
       SUM(CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END)     AS balls,
       ROUND(100.0 * SUM(COALESCE(b.Runs_Scored, 0))
             / SUM(CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END), 1) AS strike_rate
FROM   Ball_by_Ball b
JOIN Matches m ON m.Match_Id = b.Match_Id
LEFT JOIN Extra_Runs e ON (e.Match_Id, e.Over_Id, e.Ball_Id, e.Innings_No) = (b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No)
JOIN   Player p  ON p.Player_Id = b.Striker
JOIN   Venue  ve ON ve.Venue_Id = m.Venue_Id
WHERE  b.Innings_No <= 2
GROUP  BY p.Player_Id, p.Player_Name, ve.Venue_Id, ve.Venue_Name
HAVING balls >= 60                      -- minimum 60 balls at the venue
ORDER  BY strike_rate DESC
LIMIT  25;


/* =====================================================================
   SUBJECTIVE QUESTIONS
   ===================================================================== */

-- S1.
-- How does the toss decision affect the result of the match? (which
-- visualizations could be used to present your answer better) And is the
-- impact limited to only specific venues?

SELECT  COUNT(*)                                                         AS Decided_Matches,
        SUM(Toss_Winner = Match_Winner)                                  AS Toss_Winner_Won,
        ROUND(100.0 * SUM(Toss_Winner = Match_Winner) / COUNT(*), 1)     AS Toss_Winner_Win_Pct
FROM    Matches WHERE Match_Winner IS NOT NULL;

-- (b) By toss decision (bat / field)
SELECT  td.Toss_Name                                                     AS Toss_Decision,
        COUNT(*)                                                         AS Matches,
        SUM(m.Toss_Winner = m.Match_Winner)                              AS Toss_Winner_Won,
        ROUND(100.0 * SUM(m.Toss_Winner = m.Match_Winner) / COUNT(*), 1) AS Toss_Winner_Win_Pct
FROM    Matches m JOIN Toss_Decision td ON td.Toss_Id = m.Toss_Decide
WHERE   m.Match_Winner IS NOT NULL
GROUP BY td.Toss_Name;

-- (c) By season and decision
SELECT  s.Season_Year, td.Toss_Name AS Toss_Decision, COUNT(*) AS Matches,
        ROUND(100.0 * SUM(m.Toss_Winner = m.Match_Winner) / COUNT(*), 1) AS Toss_Winner_Win_Pct
FROM    Matches m
JOIN    Season s ON s.Season_Id = m.Season_Id
JOIN    Toss_Decision td ON td.Toss_Id = m.Toss_Decide
WHERE   m.Match_Winner IS NOT NULL
GROUP BY s.Season_Year, td.Toss_Name
ORDER BY s.Season_Year, td.Toss_Name;

-- (d) By venue (is the impact venue specific?)
SELECT  ve.Venue_Name,
        COUNT(*)                                                         AS Matches,
        SUM(m.Toss_Decide = 1)                                           AS Chose_Field,
        SUM(m.Toss_Decide = 2)                                           AS Chose_Bat,
        ROUND(100.0 * SUM(m.Toss_Winner = m.Match_Winner) / COUNT(*), 1) AS Toss_Winner_Win_Pct,
        ROUND(100.0 * SUM(CASE WHEN (m.Toss_Decide = 2 AND m.Match_Winner = m.Toss_Winner)
                                 OR (m.Toss_Decide = 1 AND m.Match_Winner <> m.Toss_Winner)
                               THEN 1 ELSE 0 END) / COUNT(*), 1)         AS Bat_First_Win_Pct
FROM    Matches m JOIN Venue ve ON ve.Venue_Id = m.Venue_Id
WHERE   m.Match_Winner IS NOT NULL
GROUP BY ve.Venue_Id, ve.Venue_Name
HAVING  COUNT(*) >= 5
ORDER BY Matches DESC;

-- S2.
-- Suggest some of the players who would be best fit for the team.

WITH vw_ball_detail AS (
    -- one row per ball with extras, wickets, season and venue attached
    SELECT  b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No,
            b.Team_Batting, b.Team_Bowling,
            b.Striker, b.Non_Striker, b.Bowler,
            COALESCE(b.Runs_Scored, 0)                                  AS Runs_Scored,
            COALESCE(e.Extra_Runs, 0)                                   AS Extras,
            COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)      AS Total_Runs,
            e.Extra_Type_Id,
            CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END             AS Ball_Faced,
            CASE WHEN e.Extra_Type_Id IN (2,4) THEN 0 ELSE 1 END        AS Legal_Delivery,
            COALESCE(b.Runs_Scored, 0) + CASE WHEN e.Extra_Type_Id IN (2,4)
                                 THEN e.Extra_Runs ELSE 0 END           AS Runs_Conceded,
            w.Player_Out, w.Kind_Out,
            CASE WHEN w.Kind_Out IS NOT NULL
                  AND w.Kind_Out NOT IN (3,5,9) THEN 1 ELSE 0 END       AS Bowler_Wicket,
            m.Season_Id, s.Season_Year, m.Venue_Id, m.Match_Date
    FROM Ball_by_Ball b
    JOIN Matches m            ON m.Match_Id = b.Match_Id
    JOIN Season  s            ON s.Season_Id = m.Season_Id
    LEFT JOIN Extra_Runs e    ON  e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id
                              AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
    LEFT JOIN Wicket_Taken w  ON  w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id
                              AND w.Ball_Id  = b.Ball_Id  AND w.Innings_No = b.Innings_No
    WHERE   b.Innings_No <= 2      -- super-over innings (3, 4) excluded from stats
), bat AS (
    SELECT Striker AS Player_Id, SUM(Runs_Scored) AS Runs,
           ROUND(SUM(Runs_Scored) * 100.0 / SUM(Ball_Faced), 1) AS SR
    FROM   vw_ball_detail GROUP BY Striker HAVING SUM(Ball_Faced) >= 150
),
bowl AS (
    SELECT Bowler AS Player_Id, SUM(Bowler_Wicket) AS Wickets,
           ROUND(SUM(Runs_Conceded) * 6.0 / SUM(Legal_Delivery), 2) AS Economy
    FROM   vw_ball_detail GROUP BY Bowler HAVING SUM(Legal_Delivery) >= 150
),
rcb_players AS (            -- players already in RCB's latest-season squad
    SELECT DISTINCT pm.Player_Id
    FROM   Player_Match pm JOIN Matches m ON m.Match_Id = pm.Match_Id
    WHERE  pm.Team_Id = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') AND m.Season_Id = (SELECT MAX(Season_Id) FROM Matches)
),
shortlist AS (
    SELECT 'Batsman' AS Type, p.Player_Name, bat.Runs, bat.SR AS Strike_Rate,
           NULL AS Wickets, NULL AS Economy,
           ROW_NUMBER() OVER (ORDER BY bat.Runs * bat.SR DESC) AS rn
    FROM   bat JOIN Player p ON p.Player_Id = bat.Player_Id
    WHERE  bat.Player_Id NOT IN (SELECT Player_Id FROM rcb_players)
      AND  bat.Runs >= 400 AND bat.SR >= 125
    UNION ALL
    SELECT 'Bowler', p.Player_Name, NULL, NULL, bowl.Wickets, bowl.Economy,
           ROW_NUMBER() OVER (ORDER BY bowl.Wickets / bowl.Economy DESC)
    FROM   bowl JOIN Player p ON p.Player_Id = bowl.Player_Id
    WHERE  bowl.Player_Id NOT IN (SELECT Player_Id FROM rcb_players)
      AND  bowl.Wickets >= 25 AND bowl.Economy <= 8
)
SELECT Type, Player_Name, Runs, Strike_Rate, Wickets, Economy
FROM   shortlist
WHERE  rn <= 10
ORDER BY Type, rn;

-- S3.
-- What are some of the parameters that should be focused on while selecting
-- the players?

WITH vw_ball_detail AS (
    -- one row per ball with extras, wickets, season and venue attached
    SELECT  b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No,
            b.Team_Batting, b.Team_Bowling,
            b.Striker, b.Non_Striker, b.Bowler,
            COALESCE(b.Runs_Scored, 0)                                  AS Runs_Scored,
            COALESCE(e.Extra_Runs, 0)                                   AS Extras,
            COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)      AS Total_Runs,
            e.Extra_Type_Id,
            CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END             AS Ball_Faced,
            CASE WHEN e.Extra_Type_Id IN (2,4) THEN 0 ELSE 1 END        AS Legal_Delivery,
            COALESCE(b.Runs_Scored, 0) + CASE WHEN e.Extra_Type_Id IN (2,4)
                                 THEN e.Extra_Runs ELSE 0 END           AS Runs_Conceded,
            w.Player_Out, w.Kind_Out,
            CASE WHEN w.Kind_Out IS NOT NULL
                  AND w.Kind_Out NOT IN (3,5,9) THEN 1 ELSE 0 END       AS Bowler_Wicket,
            m.Season_Id, s.Season_Year, m.Venue_Id, m.Match_Date
    FROM Ball_by_Ball b
    JOIN Matches m            ON m.Match_Id = b.Match_Id
    JOIN Season  s            ON s.Season_Id = m.Season_Id
    LEFT JOIN Extra_Runs e    ON  e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id
                              AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
    LEFT JOIN Wicket_Taken w  ON  w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id
                              AND w.Ball_Id  = b.Ball_Id  AND w.Innings_No = b.Innings_No
    WHERE   b.Innings_No <= 2      -- super-over innings (3, 4) excluded from stats
)
SELECT  p.Player_Name,
        SUM(v.Runs_Scored)                                                AS Runs,
        ROUND(SUM(v.Runs_Scored) * 100.0 / SUM(v.Ball_Faced), 1)          AS Overall_SR,
        ROUND(100.0 * SUM(CASE WHEN v.Runs_Scored IN (4,6) THEN 1 ELSE 0 END) / SUM(v.Ball_Faced), 1) AS Boundary_Pct,
        ROUND(100.0 * SUM(CASE WHEN v.Runs_Scored = 0 THEN 1 ELSE 0 END) / SUM(v.Ball_Faced), 1)     AS Dot_Pct,
        ROUND(SUM(CASE WHEN v.Over_Id <= 6 THEN v.Runs_Scored END) * 100.0 /
              NULLIF(SUM(CASE WHEN v.Over_Id <= 6 THEN v.Ball_Faced END), 0), 1)               AS Powerplay_SR,
        ROUND(SUM(CASE WHEN v.Over_Id BETWEEN 7 AND 15 THEN v.Runs_Scored END) * 100.0 /
              NULLIF(SUM(CASE WHEN v.Over_Id BETWEEN 7 AND 15 THEN v.Ball_Faced END), 0), 1)   AS Middle_SR,
        ROUND(SUM(CASE WHEN v.Over_Id >= 16 THEN v.Runs_Scored END) * 100.0 /
              NULLIF(SUM(CASE WHEN v.Over_Id >= 16 THEN v.Ball_Faced END), 0), 1)              AS Death_SR
FROM    vw_ball_detail v JOIN Player p ON p.Player_Id = v.Striker
GROUP BY p.Player_Id, p.Player_Name
HAVING  SUM(v.Ball_Faced) >= 300
ORDER BY Runs DESC
LIMIT 20;

-- S4.
-- Which players offer versatility in their skills and can contribute
-- effectively with both bat and ball? (can you visualize the data for the
-- same)

WITH vw_ball_detail AS (
    -- one row per ball with extras, wickets, season and venue attached
    SELECT  b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No,
            b.Team_Batting, b.Team_Bowling,
            b.Striker, b.Non_Striker, b.Bowler,
            COALESCE(b.Runs_Scored, 0)                                  AS Runs_Scored,
            COALESCE(e.Extra_Runs, 0)                                   AS Extras,
            COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)      AS Total_Runs,
            e.Extra_Type_Id,
            CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END             AS Ball_Faced,
            CASE WHEN e.Extra_Type_Id IN (2,4) THEN 0 ELSE 1 END        AS Legal_Delivery,
            COALESCE(b.Runs_Scored, 0) + CASE WHEN e.Extra_Type_Id IN (2,4)
                                 THEN e.Extra_Runs ELSE 0 END           AS Runs_Conceded,
            w.Player_Out, w.Kind_Out,
            CASE WHEN w.Kind_Out IS NOT NULL
                  AND w.Kind_Out NOT IN (3,5,9) THEN 1 ELSE 0 END       AS Bowler_Wicket,
            m.Season_Id, s.Season_Year, m.Venue_Id, m.Match_Date
    FROM Ball_by_Ball b
    JOIN Matches m            ON m.Match_Id = b.Match_Id
    JOIN Season  s            ON s.Season_Id = m.Season_Id
    LEFT JOIN Extra_Runs e    ON  e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id
                              AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
    LEFT JOIN Wicket_Taken w  ON  w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id
                              AND w.Ball_Id  = b.Ball_Id  AND w.Innings_No = b.Innings_No
    WHERE   b.Innings_No <= 2      -- super-over innings (3, 4) excluded from stats
), bat AS (
    SELECT Striker AS Player_Id, SUM(Runs_Scored) AS Runs,
           ROUND(SUM(Runs_Scored) * 100.0 / SUM(Ball_Faced), 1) AS Strike_Rate
    FROM   vw_ball_detail GROUP BY Striker
),
bowl AS (
    SELECT Bowler AS Player_Id, SUM(Bowler_Wicket) AS Wickets,
           ROUND(SUM(Runs_Conceded) * 6.0 / SUM(Legal_Delivery), 2) AS Economy
    FROM   vw_ball_detail GROUP BY Bowler
)
SELECT  p.Player_Name, bat.Runs, bat.Strike_Rate, bowl.Wickets, bowl.Economy
FROM    bat JOIN bowl ON bowl.Player_Id = bat.Player_Id
JOIN    Player p ON p.Player_Id = bat.Player_Id
WHERE   bat.Runs >= 200 AND bowl.Wickets >= 10
ORDER BY bat.Runs + bowl.Wickets * 20 DESC;

-- S5.
-- Are there players whose presence positively influences the morale and
-- performance of the team? (justify your answer using visualization)

WITH rcb_matches AS (
    SELECT Match_Id, CASE WHEN Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN 1 ELSE 0 END AS Won
    FROM   Matches
    WHERE  (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') IN (Team_1, Team_2) AND Match_Winner IS NOT NULL
),
rcb_squad AS (
    SELECT DISTINCT pm.Player_Id
    FROM   Player_Match pm JOIN rcb_matches r ON r.Match_Id = pm.Match_Id
    WHERE  pm.Team_Id = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
),
with_wo AS (
    SELECT  sq.Player_Id,
            SUM(CASE WHEN pm.Match_Id IS NOT NULL THEN 1 ELSE 0 END)            AS Matches_With,
            SUM(CASE WHEN pm.Match_Id IS NOT NULL THEN r.Won ELSE 0 END)        AS Wins_With,
            SUM(CASE WHEN pm.Match_Id IS NULL THEN 1 ELSE 0 END)                AS Matches_Without,
            SUM(CASE WHEN pm.Match_Id IS NULL THEN r.Won ELSE 0 END)            AS Wins_Without
    FROM    rcb_squad sq
    CROSS JOIN rcb_matches r
    LEFT JOIN Player_Match pm ON pm.Match_Id = r.Match_Id
                              AND pm.Player_Id = sq.Player_Id AND pm.Team_Id = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
    GROUP BY sq.Player_Id
),
mom AS (
    SELECT Man_of_the_Match AS Player_Id, COUNT(*) AS MoM_Awards
    FROM   Matches WHERE Man_of_the_Match IS NOT NULL GROUP BY Man_of_the_Match
)
SELECT  p.Player_Name, w.Matches_With, w.Matches_Without,
        ROUND(100.0 * w.Wins_With / w.Matches_With, 1)       AS Win_Pct_With,
        ROUND(100.0 * w.Wins_Without / w.Matches_Without, 1) AS Win_Pct_Without,
        ROUND(100.0 * w.Wins_With / w.Matches_With
            - 100.0 * w.Wins_Without / w.Matches_Without, 1) AS Win_Pct_Lift,
        COALESCE(mom.MoM_Awards, 0)                          AS MoM_Awards
FROM    with_wo w
JOIN    Player p ON p.Player_Id = w.Player_Id
LEFT JOIN mom ON mom.Player_Id = w.Player_Id
WHERE   w.Matches_With >= 8 AND w.Matches_Without >= 8
ORDER BY Win_Pct_Lift DESC;

-- S6.
-- What would you suggest to RCB before going to the mega auction?

WITH vw_ball_detail AS (
    -- one row per ball with extras, wickets, season and venue attached
    SELECT  b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No,
            b.Team_Batting, b.Team_Bowling,
            b.Striker, b.Non_Striker, b.Bowler,
            COALESCE(b.Runs_Scored, 0)                                  AS Runs_Scored,
            COALESCE(e.Extra_Runs, 0)                                   AS Extras,
            COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)      AS Total_Runs,
            e.Extra_Type_Id,
            CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END             AS Ball_Faced,
            CASE WHEN e.Extra_Type_Id IN (2,4) THEN 0 ELSE 1 END        AS Legal_Delivery,
            COALESCE(b.Runs_Scored, 0) + CASE WHEN e.Extra_Type_Id IN (2,4)
                                 THEN e.Extra_Runs ELSE 0 END           AS Runs_Conceded,
            w.Player_Out, w.Kind_Out,
            CASE WHEN w.Kind_Out IS NOT NULL
                  AND w.Kind_Out NOT IN (3,5,9) THEN 1 ELSE 0 END       AS Bowler_Wicket,
            m.Season_Id, s.Season_Year, m.Venue_Id, m.Match_Date
    FROM Ball_by_Ball b
    JOIN Matches m            ON m.Match_Id = b.Match_Id
    JOIN Season  s            ON s.Season_Id = m.Season_Id
    LEFT JOIN Extra_Runs e    ON  e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id
                              AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
    LEFT JOIN Wicket_Taken w  ON  w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id
                              AND w.Ball_Id  = b.Ball_Id  AND w.Innings_No = b.Innings_No
    WHERE   b.Innings_No <= 2      -- super-over innings (3, 4) excluded from stats
)
SELECT  p.Player_Name, v.Season_Year,
        SUM(CASE WHEN v.Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') AND v.Striker = p.Player_Id THEN v.Runs_Scored ELSE 0 END) AS Runs,
        SUM(CASE WHEN v.Team_Bowling = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') AND v.Bowler  = p.Player_Id THEN v.Bowler_Wicket ELSE 0 END) AS Wickets
FROM    vw_ball_detail v
JOIN    Player p ON p.Player_Id IN (v.Striker, v.Bowler)
WHERE   (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') IN (v.Team_Batting, v.Team_Bowling)
GROUP BY p.Player_Id, p.Player_Name, v.Season_Year
HAVING  Runs > 0 OR Wickets > 0
ORDER BY v.Season_Year, Runs DESC, Wickets DESC;

-- S7.
-- What do you think could be the factors contributing to the high-scoring
-- matches and the impact on viewership and team strategies

WITH vw_ball_detail AS (
    -- one row per ball with extras, wickets, season and venue attached
    SELECT  b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No,
            b.Team_Batting, b.Team_Bowling,
            b.Striker, b.Non_Striker, b.Bowler,
            COALESCE(b.Runs_Scored, 0)                                  AS Runs_Scored,
            COALESCE(e.Extra_Runs, 0)                                   AS Extras,
            COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)      AS Total_Runs,
            e.Extra_Type_Id,
            CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END             AS Ball_Faced,
            CASE WHEN e.Extra_Type_Id IN (2,4) THEN 0 ELSE 1 END        AS Legal_Delivery,
            COALESCE(b.Runs_Scored, 0) + CASE WHEN e.Extra_Type_Id IN (2,4)
                                 THEN e.Extra_Runs ELSE 0 END           AS Runs_Conceded,
            w.Player_Out, w.Kind_Out,
            CASE WHEN w.Kind_Out IS NOT NULL
                  AND w.Kind_Out NOT IN (3,5,9) THEN 1 ELSE 0 END       AS Bowler_Wicket,
            m.Season_Id, s.Season_Year, m.Venue_Id, m.Match_Date
    FROM Ball_by_Ball b
    JOIN Matches m            ON m.Match_Id = b.Match_Id
    JOIN Season  s            ON s.Season_Id = m.Season_Id
    LEFT JOIN Extra_Runs e    ON  e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id
                              AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
    LEFT JOIN Wicket_Taken w  ON  w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id
                              AND w.Ball_Id  = b.Ball_Id  AND w.Innings_No = b.Innings_No
    WHERE   b.Innings_No <= 2      -- super-over innings (3, 4) excluded from stats
), match_totals AS (
    SELECT Match_Id, Venue_Id, SUM(Total_Runs) AS Total_Runs,
           SUM(CASE WHEN Runs_Scored IN (4,6) THEN 1 ELSE 0 END) AS Boundaries
    FROM   vw_ball_detail GROUP BY Match_Id, Venue_Id
)
SELECT  ve.Venue_Name,
        COUNT(*)                         AS Matches,
        ROUND(AVG(mt.Total_Runs), 1)     AS Avg_Match_Total,
        ROUND(AVG(mt.Boundaries), 1)     AS Avg_Boundaries,
        SUM(mt.Total_Runs >= 340)        AS High_Scoring_Matches
FROM    match_totals mt JOIN Venue ve ON ve.Venue_Id = mt.Venue_Id
GROUP BY ve.Venue_Id, ve.Venue_Name
HAVING  COUNT(*) >= 5
ORDER BY Avg_Match_Total DESC;

-- (b) High-scoring vs normal matches: effect of toss decision / chasing
WITH vw_ball_detail AS (
    -- one row per ball with extras, wickets, season and venue attached
    SELECT  b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No,
            b.Team_Batting, b.Team_Bowling,
            b.Striker, b.Non_Striker, b.Bowler,
            COALESCE(b.Runs_Scored, 0)                                  AS Runs_Scored,
            COALESCE(e.Extra_Runs, 0)                                   AS Extras,
            COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)      AS Total_Runs,
            e.Extra_Type_Id,
            CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END             AS Ball_Faced,
            CASE WHEN e.Extra_Type_Id IN (2,4) THEN 0 ELSE 1 END        AS Legal_Delivery,
            COALESCE(b.Runs_Scored, 0) + CASE WHEN e.Extra_Type_Id IN (2,4)
                                 THEN e.Extra_Runs ELSE 0 END           AS Runs_Conceded,
            w.Player_Out, w.Kind_Out,
            CASE WHEN w.Kind_Out IS NOT NULL
                  AND w.Kind_Out NOT IN (3,5,9) THEN 1 ELSE 0 END       AS Bowler_Wicket,
            m.Season_Id, s.Season_Year, m.Venue_Id, m.Match_Date
    FROM Ball_by_Ball b
    JOIN Matches m            ON m.Match_Id = b.Match_Id
    JOIN Season  s            ON s.Season_Id = m.Season_Id
    LEFT JOIN Extra_Runs e    ON  e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id
                              AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
    LEFT JOIN Wicket_Taken w  ON  w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id
                              AND w.Ball_Id  = b.Ball_Id  AND w.Innings_No = b.Innings_No
    WHERE   b.Innings_No <= 2      -- super-over innings (3, 4) excluded from stats
), match_totals AS (
    SELECT Match_Id, SUM(Total_Runs) AS Total_Runs FROM vw_ball_detail GROUP BY Match_Id
)
SELECT  CASE WHEN mt.Total_Runs >= 340 THEN 'High scoring (>=340)' ELSE 'Normal' END AS Match_Type,
        td.Toss_Name                                      AS Toss_Decision,
        COUNT(*)                                          AS Matches,
        ROUND(AVG(mt.Total_Runs), 1)                      AS Avg_Total
FROM    match_totals mt
JOIN    Matches m ON m.Match_Id = mt.Match_Id
JOIN    Toss_Decision td ON td.Toss_Id = m.Toss_Decide
GROUP BY Match_Type, td.Toss_Name
ORDER BY Match_Type, td.Toss_Name;

-- (c) Average match total by season (trend - proxy for scoring conditions)
WITH vw_ball_detail AS (
    -- one row per ball with extras, wickets, season and venue attached
    SELECT  b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No,
            b.Team_Batting, b.Team_Bowling,
            b.Striker, b.Non_Striker, b.Bowler,
            COALESCE(b.Runs_Scored, 0)                                  AS Runs_Scored,
            COALESCE(e.Extra_Runs, 0)                                   AS Extras,
            COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)      AS Total_Runs,
            e.Extra_Type_Id,
            CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END             AS Ball_Faced,
            CASE WHEN e.Extra_Type_Id IN (2,4) THEN 0 ELSE 1 END        AS Legal_Delivery,
            COALESCE(b.Runs_Scored, 0) + CASE WHEN e.Extra_Type_Id IN (2,4)
                                 THEN e.Extra_Runs ELSE 0 END           AS Runs_Conceded,
            w.Player_Out, w.Kind_Out,
            CASE WHEN w.Kind_Out IS NOT NULL
                  AND w.Kind_Out NOT IN (3,5,9) THEN 1 ELSE 0 END       AS Bowler_Wicket,
            m.Season_Id, s.Season_Year, m.Venue_Id, m.Match_Date
    FROM Ball_by_Ball b
    JOIN Matches m            ON m.Match_Id = b.Match_Id
    JOIN Season  s            ON s.Season_Id = m.Season_Id
    LEFT JOIN Extra_Runs e    ON  e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id
                              AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
    LEFT JOIN Wicket_Taken w  ON  w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id
                              AND w.Ball_Id  = b.Ball_Id  AND w.Innings_No = b.Innings_No
    WHERE   b.Innings_No <= 2      -- super-over innings (3, 4) excluded from stats
)
SELECT  Season_Year, COUNT(DISTINCT Match_Id) AS Matches,
        ROUND(SUM(Total_Runs) / COUNT(DISTINCT Match_Id), 1) AS Avg_Match_Total,
        ROUND(100.0 * SUM(CASE WHEN Runs_Scored IN (4,6) THEN 1 ELSE 0 END) / SUM(Legal_Delivery), 1) AS Boundary_Ball_Pct
FROM    vw_ball_detail GROUP BY Season_Year ORDER BY Season_Year;

-- S8.
-- Analyze the impact of home-ground advantage on team performance and
-- identify strategies to maximize this advantage for RCB.

SELECT  CASE WHEN m.Venue_Id = 1 THEN 'Home (Chinnaswamy)' ELSE 'Away / neutral' END AS Ground,
        COUNT(*)                                                      AS Matches,
        SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore'))                                    AS Wins,
        SUM(m.Match_Winner IS NOT NULL AND m.Match_Winner <> (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore'))    AS Losses,
        ROUND(100.0 * SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) /
              NULLIF(SUM(m.Match_Winner IS NOT NULL), 0), 1)          AS Win_Pct
FROM    Matches m
WHERE   (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') IN (m.Team_1, m.Team_2)
GROUP BY Ground;

-- (b) Home record by season
SELECT  s.Season_Year, COUNT(*) AS Home_Matches, SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) AS Wins,
        ROUND(100.0 * SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) / COUNT(*), 1) AS Win_Pct
FROM    Matches m JOIN Season s ON s.Season_Id = m.Season_Id
WHERE   (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') IN (m.Team_1, m.Team_2) AND m.Venue_Id = 1
GROUP BY s.Season_Year ORDER BY s.Season_Year;

-- (c) At home: bat first vs chase, and toss impact
SELECT  td.Toss_Name AS Toss_Decision, (m.Toss_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) AS RCB_Won_Toss,
        COUNT(*) AS Matches, SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) AS RCB_Wins
FROM    Matches m JOIN Toss_Decision td ON td.Toss_Id = m.Toss_Decide
WHERE   (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') IN (m.Team_1, m.Team_2) AND m.Venue_Id = 1
GROUP BY td.Toss_Name, RCB_Won_Toss;

-- (d) Which RCB players over-perform at home (batting)
WITH vw_ball_detail AS (
    -- one row per ball with extras, wickets, season and venue attached
    SELECT  b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No,
            b.Team_Batting, b.Team_Bowling,
            b.Striker, b.Non_Striker, b.Bowler,
            COALESCE(b.Runs_Scored, 0)                                  AS Runs_Scored,
            COALESCE(e.Extra_Runs, 0)                                   AS Extras,
            COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)      AS Total_Runs,
            e.Extra_Type_Id,
            CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END             AS Ball_Faced,
            CASE WHEN e.Extra_Type_Id IN (2,4) THEN 0 ELSE 1 END        AS Legal_Delivery,
            COALESCE(b.Runs_Scored, 0) + CASE WHEN e.Extra_Type_Id IN (2,4)
                                 THEN e.Extra_Runs ELSE 0 END           AS Runs_Conceded,
            w.Player_Out, w.Kind_Out,
            CASE WHEN w.Kind_Out IS NOT NULL
                  AND w.Kind_Out NOT IN (3,5,9) THEN 1 ELSE 0 END       AS Bowler_Wicket,
            m.Season_Id, s.Season_Year, m.Venue_Id, m.Match_Date
    FROM Ball_by_Ball b
    JOIN Matches m            ON m.Match_Id = b.Match_Id
    JOIN Season  s            ON s.Season_Id = m.Season_Id
    LEFT JOIN Extra_Runs e    ON  e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id
                              AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
    LEFT JOIN Wicket_Taken w  ON  w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id
                              AND w.Ball_Id  = b.Ball_Id  AND w.Innings_No = b.Innings_No
    WHERE   b.Innings_No <= 2      -- super-over innings (3, 4) excluded from stats
)
SELECT  p.Player_Name,
        SUM(CASE WHEN v.Venue_Id = 1 THEN v.Runs_Scored ELSE 0 END)     AS Home_Runs,
        ROUND(SUM(CASE WHEN v.Venue_Id = 1 THEN v.Runs_Scored END) * 100.0 /
              NULLIF(SUM(CASE WHEN v.Venue_Id = 1 THEN v.Ball_Faced END), 0), 1)   AS Home_SR,
        SUM(CASE WHEN v.Venue_Id <> 1 THEN v.Runs_Scored ELSE 0 END)    AS Away_Runs,
        ROUND(SUM(CASE WHEN v.Venue_Id <> 1 THEN v.Runs_Scored END) * 100.0 /
              NULLIF(SUM(CASE WHEN v.Venue_Id <> 1 THEN v.Ball_Faced END), 0), 1)  AS Away_SR
FROM    vw_ball_detail v JOIN Player p ON p.Player_Id = v.Striker
WHERE   v.Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
GROUP BY p.Player_Id, p.Player_Name
HAVING  SUM(CASE WHEN v.Venue_Id = 1 THEN v.Ball_Faced ELSE 0 END) >= 60
ORDER BY Home_Runs DESC;

-- S9.
-- Come up with a visual and analytical analysis of the RCB's past season's
-- performance and potential reasons for them not winning a trophy.

SELECT  s.Season_Year, COUNT(*) AS Matches, SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) AS Wins,
        SUM(m.Match_Winner IS NOT NULL AND m.Match_Winner <> (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) AS Losses,
        ROUND(100.0 * SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) / COUNT(*), 1) AS Win_Pct
FROM    Matches m JOIN Season s ON s.Season_Id = m.Season_Id
WHERE   (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') IN (m.Team_1, m.Team_2)
GROUP BY s.Season_Year ORDER BY s.Season_Year;

-- (b) RCB vs league average, by phase (runs per over scored / conceded)
WITH vw_ball_detail AS (
    -- one row per ball with extras, wickets, season and venue attached
    SELECT  b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No,
            b.Team_Batting, b.Team_Bowling,
            b.Striker, b.Non_Striker, b.Bowler,
            COALESCE(b.Runs_Scored, 0)                                  AS Runs_Scored,
            COALESCE(e.Extra_Runs, 0)                                   AS Extras,
            COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)      AS Total_Runs,
            e.Extra_Type_Id,
            CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END             AS Ball_Faced,
            CASE WHEN e.Extra_Type_Id IN (2,4) THEN 0 ELSE 1 END        AS Legal_Delivery,
            COALESCE(b.Runs_Scored, 0) + CASE WHEN e.Extra_Type_Id IN (2,4)
                                 THEN e.Extra_Runs ELSE 0 END           AS Runs_Conceded,
            w.Player_Out, w.Kind_Out,
            CASE WHEN w.Kind_Out IS NOT NULL
                  AND w.Kind_Out NOT IN (3,5,9) THEN 1 ELSE 0 END       AS Bowler_Wicket,
            m.Season_Id, s.Season_Year, m.Venue_Id, m.Match_Date
    FROM Ball_by_Ball b
    JOIN Matches m            ON m.Match_Id = b.Match_Id
    JOIN Season  s            ON s.Season_Id = m.Season_Id
    LEFT JOIN Extra_Runs e    ON  e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id
                              AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
    LEFT JOIN Wicket_Taken w  ON  w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id
                              AND w.Ball_Id  = b.Ball_Id  AND w.Innings_No = b.Innings_No
    WHERE   b.Innings_No <= 2      -- super-over innings (3, 4) excluded from stats
)
SELECT  CASE WHEN Over_Id <= 6 THEN '1 Powerplay (1-6)'
             WHEN Over_Id <= 15 THEN '2 Middle (7-15)' ELSE '3 Death (16-20)' END AS Phase,
        ROUND(SUM(CASE WHEN Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN Total_Runs END) * 6.0 /
              SUM(CASE WHEN Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN Legal_Delivery END), 2)  AS RCB_Run_Rate,
        ROUND(SUM(CASE WHEN Team_Batting <> (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN Total_Runs END) * 6.0 /
              SUM(CASE WHEN Team_Batting <> (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN Legal_Delivery END), 2) AS League_Run_Rate_Rest,
        ROUND(SUM(CASE WHEN Team_Bowling = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN Runs_Conceded END) * 6.0 /
              SUM(CASE WHEN Team_Bowling = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN Legal_Delivery END), 2)  AS RCB_Economy,
        ROUND(SUM(CASE WHEN Team_Bowling <> (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN Runs_Conceded END) * 6.0 /
              SUM(CASE WHEN Team_Bowling <> (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN Legal_Delivery END), 2) AS League_Economy_Rest
FROM    vw_ball_detail
GROUP BY Phase ORDER BY Phase;

-- (c) Dependence on a few batsmen (share of RCB runs by top players)
WITH vw_ball_detail AS (
    -- one row per ball with extras, wickets, season and venue attached
    SELECT  b.Match_Id, b.Over_Id, b.Ball_Id, b.Innings_No,
            b.Team_Batting, b.Team_Bowling,
            b.Striker, b.Non_Striker, b.Bowler,
            COALESCE(b.Runs_Scored, 0)                                  AS Runs_Scored,
            COALESCE(e.Extra_Runs, 0)                                   AS Extras,
            COALESCE(b.Runs_Scored, 0) + COALESCE(e.Extra_Runs, 0)      AS Total_Runs,
            e.Extra_Type_Id,
            CASE WHEN e.Extra_Type_Id = 2 THEN 0 ELSE 1 END             AS Ball_Faced,
            CASE WHEN e.Extra_Type_Id IN (2,4) THEN 0 ELSE 1 END        AS Legal_Delivery,
            COALESCE(b.Runs_Scored, 0) + CASE WHEN e.Extra_Type_Id IN (2,4)
                                 THEN e.Extra_Runs ELSE 0 END           AS Runs_Conceded,
            w.Player_Out, w.Kind_Out,
            CASE WHEN w.Kind_Out IS NOT NULL
                  AND w.Kind_Out NOT IN (3,5,9) THEN 1 ELSE 0 END       AS Bowler_Wicket,
            m.Season_Id, s.Season_Year, m.Venue_Id, m.Match_Date
    FROM Ball_by_Ball b
    JOIN Matches m            ON m.Match_Id = b.Match_Id
    JOIN Season  s            ON s.Season_Id = m.Season_Id
    LEFT JOIN Extra_Runs e    ON  e.Match_Id = b.Match_Id AND e.Over_Id = b.Over_Id
                              AND e.Ball_Id  = b.Ball_Id  AND e.Innings_No = b.Innings_No
    LEFT JOIN Wicket_Taken w  ON  w.Match_Id = b.Match_Id AND w.Over_Id = b.Over_Id
                              AND w.Ball_Id  = b.Ball_Id  AND w.Innings_No = b.Innings_No
    WHERE   b.Innings_No <= 2      -- super-over innings (3, 4) excluded from stats
)
SELECT  p.Player_Name, SUM(v.Runs_Scored) AS Runs,
        ROUND(100.0 * SUM(v.Runs_Scored) / SUM(SUM(v.Runs_Scored)) OVER (), 1) AS Pct_Of_Team_Bat_Runs
FROM    vw_ball_detail v JOIN Player p ON p.Player_Id = v.Striker
WHERE   v.Team_Batting = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')
GROUP BY p.Player_Id, p.Player_Name
ORDER BY Runs DESC LIMIT 10;

-- (d) Record against each opponent
SELECT  t.Team_Name AS Opponent, COUNT(*) AS Matches, SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) AS Wins,
        ROUND(100.0 * SUM(m.Match_Winner = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore')) / COUNT(*), 1) AS Win_Pct
FROM    Matches m
JOIN    Team t ON t.Team_Id = CASE WHEN m.Team_1 = (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') THEN m.Team_2 ELSE m.Team_1 END
WHERE   (SELECT Team_Id FROM Team WHERE Team_Name = 'Royal Challengers Bangalore') IN (m.Team_1, m.Team_2)
GROUP BY t.Team_Id, t.Team_Name ORDER BY Win_Pct;

-- S10.
-- How would you approach this problem, if the objective and subjective
-- questions weren't given?

SELECT 'Matches: rows / seasons / first / last' AS check_name,
       CONCAT(COUNT(*), ' / ', COUNT(DISTINCT Season_Id), ' / ',
              MIN(Match_Date), ' / ', MAX(Match_Date)) AS result
FROM Matches
UNION ALL
SELECT 'Matches: no winner (ties / no result)', COUNT(*)
FROM Matches WHERE Match_Winner IS NULL
UNION ALL
SELECT 'Players: rows / NULL DOB', CONCAT(COUNT(*), ' / ', SUM(DOB IS NULL))
FROM Player
UNION ALL
SELECT 'Ball_by_Ball: rows / NULL Runs_Scored',
       CONCAT(COUNT(*), ' / ', SUM(Runs_Scored IS NULL))
FROM Ball_by_Ball
UNION ALL
SELECT 'Matches with no ball data', COUNT(*)
FROM Matches m
WHERE NOT EXISTS (SELECT 1 FROM Ball_by_Ball b WHERE b.Match_Id = m.Match_Id)
UNION ALL
SELECT 'Ball_by_Ball orphan Match_Id', COUNT(*)
FROM Ball_by_Ball b
WHERE NOT EXISTS (SELECT 1 FROM Matches m WHERE m.Match_Id = b.Match_Id);

-- S11.
-- In the "Match" table, some entries in the "Opponent_Team" column are
-- incorrectly spelled as "Delhi_Capitals" instead of "Delhi_Daredevils".
-- Write an SQL query to replace all occurrences of "Delhi_Capitals" with
-- "Delhi_Daredevils".

SET SQL_SAFE_UPDATES = 0;

UPDATE Team
SET    Team_Name = 'Delhi_Daredevils'
WHERE  Team_Name = 'Delhi_Capitals';

SET SQL_SAFE_UPDATES = 1;

-- Check that no 'Delhi_Capitals' remain:
SELECT * FROM Team WHERE Team_Name LIKE 'Delhi%';

/* ===================================== END OF FILE ===================================== */
