/* =====================================================================
   RCB IPL STRATEGY — STUDENT ANSWER TEMPLATE
   ===================================================================== */

USE ipl;


/* =====================================================================
   OBJECTIVE QUESTIONS
   ===================================================================== */

-- O1.
-- List the different dtypes of columns in table "ball_by_ball" (using
-- information schema)

select column_name, data_type, is_nullable, column_key
from information_schema.columns
where lower(table_name) = 'ball_by_ball'
order by ordinal_position;


-- O2.
-- What is the total number of runs scored in 1st season by RCB (bonus: also
-- include the extra runs using the extra runs table)


with extra_totals as (
    select
        match_id,
        over_id,
        ball_id,
        innings_no,
        sum(extra_runs) as extra_runs
    from extra_runs
    group by match_id, over_id, ball_id, innings_no
)
select
    coalesce(sum(b.runs_scored), 0) as batting_runs,
    coalesce(sum(e.extra_runs), 0) as extra_runs,
    coalesce(sum(b.runs_scored), 0) +
        coalesce(sum(e.extra_runs), 0) as total_runs
from ball_by_ball b
join matches m
    on b.match_id = m.match_id
left join extra_totals e
    on b.match_id = e.match_id
    and b.over_id = e.over_id
    and b.ball_id = e.ball_id
    and b.innings_no = e.innings_no
where b.team_batting = 2
    and m.season_id = (
        select min(season_id)
        from matches
    );


-- O3.
-- How many players were more than the age of 25 during season 2014?

select count(distinct p.player_id) as players_above_25
from player p
join player_match pm on pm.player_id = p.player_id
join matches m on m.match_id = pm.match_id
join season s on s.season_id = m.season_id
where s.season_year = 2014
and 2014 - year(p.dob) > 25;

-- O4.
-- How many matches did RCB win in 2013?

select count(*) as rcb_wins_2013
from matches m
join season s on s.season_id = m.season_id
where s.season_year = 2013
and m.match_winner = 2;


-- O5.
-- List the top 10 players according to their strike rate in the last 4
-- seasons

select
    p.player_name as Player_Name,
    sum(b.runs_scored) as runs,
    count(*) - sum(
        case
            when exists (
                select 1
                from extra_runs e
                where e.match_id = b.match_id
                  and e.over_id = b.over_id
                  and e.ball_id = b.ball_id
                  and e.innings_no = b.innings_no
                  and e.extra_type_id = 2
            ) then 1
            else 0
        end
    ) as balls_faced,
    round(
        sum(b.runs_scored) * 100.0 /
        nullif(
            count(*) - sum(
                case
                    when exists (
                        select 1
                        from extra_runs e
                        where e.match_id = b.match_id
                          and e.over_id = b.over_id
                          and e.ball_id = b.ball_id
                          and e.innings_no = b.innings_no
                          and e.extra_type_id = 2
                    ) then 1
                    else 0
                end
            ), 0
        ), 2
    ) as strike_rate
from ball_by_ball b
join matches m
    on b.match_id = m.match_id
join season s
    on m.season_id = s.season_id
join player p
    on b.striker = p.player_id
where s.season_year >= (
    select max(season_year) - 3
    from season
)
group by p.player_id, p.player_name
having balls_faced >= 100
order by strike_rate desc
limit 10;


-- O6.
-- What are the average runs scored by each batsman considering all the
-- seasons?

select
    p.player_name as Player_Name,
    sum(b.runs_scored) as total_runs,
    count(distinct b.match_id) as matches,
    round(sum(b.runs_scored) / count(distinct b.match_id), 2) as avg_runs_per_match
from ball_by_ball b
join player p on p.player_id = b.striker
group by p.player_id, p.player_name
order by avg_runs_per_match desc;

-- O7.
-- What are the average wickets taken by each bowler considering all the
-- seasons?
select
    p.player_name as Player_Name,
    count(*) as total_wickets,
    count(distinct b.match_id) as matches,
    round(count(*) / count(distinct b.match_id), 2) as avg_wickets_per_match
from wicket_taken w
join ball_by_ball b
    on b.match_id = w.match_id
   and b.over_id = w.over_id
   and b.ball_id = w.ball_id
   and b.innings_no = w.innings_no
join player p on p.player_id = b.bowler
where w.kind_out not in (3, 5, 9)
group by p.player_id, p.player_name
order by avg_wickets_per_match desc;


-- O8.
-- List all the players who have average runs scored greater than the overall
-- average and who have taken wickets greater than the overall average

with bat as (
    select striker as player_id,
           sum(runs_scored) / count(distinct match_id) as avg_runs
    from ball_by_ball
    group by striker
),
bowl as (
    select b.bowler as player_id,
           count(*) / count(distinct b.match_id) as avg_wkts
    from wicket_taken w
    join ball_by_ball b
        on b.match_id = w.match_id
       and b.over_id = w.over_id
       and b.ball_id = w.ball_id
       and b.innings_no = w.innings_no
    where w.kind_out not in (3, 5, 9)
    group by b.bowler
)
select
    p.player_name as Player_Name,
    round(bat.avg_runs, 2) as avg_runs,
    round(bowl.avg_wkts, 2) as avg_wkts
from bat
join bowl on bowl.player_id = bat.player_id
join player p on p.player_id = bat.player_id
where bat.avg_runs > (select avg(avg_runs) from bat)
  and bowl.avg_wkts > (select avg(avg_wkts) from bowl)
order by p.player_name;

-- O9.
-- Create a table rcb_record table that shows the wins and losses of RCB in an
-- individual venue.

drop table if exists rcb_record;

create table rcb_record as
select
    v.venue_id as Venue_Id,
    v.venue_name as Venue_Name,
    sum(case when m.match_winner = 2 then 1 else 0 end) as wins,
    sum(case when m.match_winner is not null and m.match_winner <> 2 then 1 else 0 end) as losses
from matches m
join venue v on v.venue_id = m.venue_id
where m.team_1 = 2 or m.team_2 = 2
group by v.venue_id, v.venue_name;

select * from rcb_record order by Venue_Id;

-- O10.
-- What is the impact of bowling style on wickets taken?

select
    bs.bowling_skill as bowling_style,
    count(*) as total_wickets,
    count(distinct b.bowler) as num_bowlers,
    round(count(*) / count(distinct b.bowler), 2) as wickets_per_bowler
from wicket_taken w
join ball_by_ball b
    on b.match_id = w.match_id
   and b.over_id = w.over_id
   and b.ball_id = w.ball_id
   and b.innings_no = w.innings_no
join player p on p.player_id = b.bowler
join bowling_style bs on bs.bowling_id = p.bowling_skill
where w.kind_out not in (3, 5, 9)
group by bs.bowling_id, bs.bowling_skill
order by total_wickets desc;

-- O11.
-- Write the SQL query to provide a status of whether the performance of the
-- team is better than the previous year's performance on the basis of the
-- number of runs scored by the team in the season and the number of
-- wickets taken


with runs as (

    select
        s.season_year,
        sum(b.runs_scored) as runs
    from season s
    join matches m
        on s.season_id = m.season_id
    join ball_by_ball b
        on m.match_id = b.match_id
    where s.season_year between 2013 and 2016
    group by s.season_year
),

wickets as (

    select
        s.season_year,
        count(w.match_id) as wkts
    from season s
    join matches m
        on s.season_id = m.season_id
    join wicket_taken w
        on m.match_id = w.match_id
    where s.season_year between 2013 and 2016
    group by s.season_year
),

season_stats as (

    select
        r.season_year,
        r.runs,
        w.wkts
    from runs r
    join wickets w
        on r.season_year = w.season_year
),

comparison as (

    select
        season_year,
        runs,
        wkts,
        runs - lag(runs) over (order by season_year)
            as runs_vs_prev,
        wkts - lag(wkts) over (order by season_year)
            as wkts_vs_prev
    from season_stats
)

select
    season_year,
    runs,
    wkts,
    runs_vs_prev,
    wkts_vs_prev,
    case
        when runs_vs_prev is null then 'no previous year'
        when runs_vs_prev > 0 and wkts_vs_prev > 0
            then 'better'
        else 'not better'
    end as performance_status
from comparison
order by season_year;


-- O12.
-- Can you derive more KPIs for the team strategy?
select
    s.season_year,
    count(m.match_id) as played,
    sum(case when m.match_winner = 2 then 1 else 0 end) as wins,
    round(sum(case when m.match_winner = 2 then 1 else 0 end) * 100.0
    / count(m.match_id), 2) as win_pct
from season s
join matches m
    on s.season_id = m.season_id
where s.season_year between 2013 and 2016
and (m.team_1 = 2 or m.team_2 = 2)
group by s.season_year
order by s.season_year;

select
    round(
        sum(case
            when b.runs_scored in (4, 6) then b.runs_scored
            else 0
        end) * 100.0
        / sum(b.runs_scored + coalesce(e.extra_runs, 0)),
        2
    ) as pct_runs_from_boundaries
from ball_by_ball b
left join extra_runs e
    on b.match_id = e.match_id
    and b.over_id = e.over_id
    and b.ball_id = e.ball_id
    and b.innings_no = e.innings_no
where b.team_batting = 2;

select
    p.player_name,
    sum(b.runs_scored) as runs
from ball_by_ball b
join player p
    on b.striker = p.player_id
where b.team_batting = 2
group by p.player_id, p.player_name
order by runs desc
limit 5;

-- O13.
-- Using SQL, write a query to find out the average wickets taken by each
-- bowler in each venue. Also, rank bowlers within each venue based on their
-- average wickets.

with bowler_matches as (
    select
        m.venue_id,
        b.bowler,
        count(distinct b.match_id) as matches_bowled
    from ball_by_ball b
    join matches m
        on b.match_id = m.match_id
    group by m.venue_id, b.bowler
),

wicket_counts as (
    select
        m.venue_id,
        b.bowler,
        count(*) as wickets
    from wicket_taken w
    join ball_by_ball b
        on w.match_id = b.match_id
        and w.over_id = b.over_id
        and w.ball_id = b.ball_id
        and w.innings_no = b.innings_no
    join matches m
        on w.match_id = m.match_id
    where w.kind_out not in (3, 5, 9)
    group by m.venue_id, b.bowler
)

select
    v.venue_name,
    p.player_name,
    w.wickets,
    round(w.wickets / bm.matches_bowled, 2) as avg_wickets,
    rank() over (
        partition by v.venue_id
        order by w.wickets / bm.matches_bowled desc
    ) as venue_rank
from wicket_counts w
join bowler_matches bm
    on w.venue_id = bm.venue_id
    and w.bowler = bm.bowler
join venue v
    on w.venue_id = v.venue_id
join player p
    on w.bowler = p.player_id
order by v.venue_name, venue_rank;

-- O14.
-- Which of the given players have consistently performed well in past
-- seasons? (will you use any visualization to solve the problem)

with player_season as (
    select
        p.player_id,
        p.player_name,
        s.season_year,
        sum(b.runs_scored) as season_runs
    from ball_by_ball b
    join player p
        on b.striker = p.player_id
    join matches m
        on b.match_id = m.match_id
    join season s
        on m.season_id = s.season_id
    where s.season_year between 2013 and 2016
    group by p.player_id, p.player_name, s.season_year
),

ranked as (
    select
        *,
        row_number() over (
            partition by player_id
            order by season_runs asc, season_year
        ) as worst_rn,
        row_number() over (
            partition by player_id
            order by season_runs desc, season_year
        ) as best_rn
    from player_season
)

select
    player_name,
    count(*) as seasons_played,
    round(avg(season_runs), 2) as avg_runs_per_season,
    max(case when worst_rn = 1 then season_year end) as worst_season,
    max(case when best_rn = 1 then season_year end) as best_season,
    round(stddev_pop(season_runs), 2) as runs_stddev
from ranked
group by player_id, player_name
having count(*) = 4
order by runs_stddev;

-- O15.
-- Are there players whose performance is more suited to specific venues or
-- conditions? (how would you present this using charts?)

select
    p.player_name as Player_Name,
    v.venue_name as Venue_Name,
    sum(b.runs_scored) as runs,
    count(*) as balls,
    round(sum(b.runs_scored) * 100.0 / count(*), 2) as strike_rate
from ball_by_ball b
join player p
    on b.striker = p.player_id
join matches m
    on b.match_id = m.match_id
join venue v
    on m.venue_id = v.venue_id
where not exists (
    select 1
    from extra_runs e
    join extra_type et
        on e.extra_type_id = et.extra_id
    where e.match_id = b.match_id
      and e.over_id = b.over_id
      and e.ball_id = b.ball_id
      and e.innings_no = b.innings_no
      and et.extra_name = 'wides'
)
group by
    p.player_id,
    p.player_name,
    v.venue_id,
    v.venue_name
having count(*) >= 60
order by
    strike_rate desc,
    runs desc
limit 25;


/* =====================================================================
   SUBJECTIVE QUESTIONS
   ===================================================================== */

-- S1.
-- How does the toss decision affect the result of the match? (which
-- visualizations could be used to present your answer better) And is the
-- impact limited to only specific venues?

select count(*) as matches,
       sum(toss_winner = match_winner) as toss_winner_won,
       round(100 * avg(toss_winner = match_winner), 1) as win_pct
from matches
where outcome_type = 1;


select td.toss_name as decision,
       count(*) as matches,
       sum(m.toss_winner = m.match_winner) as toss_winner_won,
       round(100 * avg(m.toss_winner = m.match_winner), 1) as win_pct
from matches m
join toss_decision td on m.toss_decide = td.toss_id
where m.outcome_type = 1
group by td.toss_name;


select v.venue_name,
       count(*) as matches,
       round(100 * avg(m.toss_winner = m.match_winner), 1) as toss_winner_win_pct,
       round(100 * avg(
           (m.toss_decide = 1 and m.toss_winner = m.match_winner) or
           (m.toss_decide = 2 and m.toss_winner <> m.match_winner)
       ), 1) as chasing_win_pct
from matches m
join venue v on m.venue_id = v.venue_id
where m.outcome_type = 1
group by v.venue_name
having count(*) >= 13
order by matches desc;

-- S2.
-- Suggest some of the players who would be best fit for the team.

select
    p.player_name,
    count(*) as balls_faced,
    sum(b.runs_scored) as runs,
    round(
        sum(b.runs_scored) * 100.0 / count(*), 2
    ) as strike_rate
from ball_by_ball b
join player p
    on b.striker = p.player_id
where not exists (
    select 1
    from extra_runs e
    where e.match_id = b.match_id
      and e.over_id = b.over_id
      and e.ball_id = b.ball_id
      and e.innings_no = b.innings_no
      and e.extra_type_id = 2
)
group by p.player_id, p.player_name
having count(*) >= 400
order by runs desc, strike_rate desc;

with delivery_extras as (
    select
        match_id,
        over_id,
        ball_id,
        innings_no,
        sum(extra_runs) as extra_runs,
        max(extra_type_id = 2) as is_wide,
        max(extra_type_id = 4) as is_no_ball
    from extra_runs
    group by match_id, over_id, ball_id, innings_no
),

delivery_wickets as (
    select
        match_id,
        over_id,
        ball_id,
        innings_no,
        count(*) as wickets
    from wicket_taken
    where kind_out in (1, 2, 4, 6, 7, 8)
    group by match_id, over_id, ball_id, innings_no
),

bowling_stats as (
    select
        b.bowler,
        count(*) as deliveries,
        sum(
            b.runs_scored +
            case
                when coalesce(e.is_wide, 0) = 1
                  or coalesce(e.is_no_ball, 0) = 1
                then coalesce(e.extra_runs, 0)
                else 0
            end
        ) as runs_conceded,
        sum(coalesce(w.wickets, 0)) as wickets
    from ball_by_ball b
    left join delivery_extras e
        on b.match_id = e.match_id
       and b.over_id = e.over_id
       and b.ball_id = e.ball_id
       and b.innings_no = e.innings_no
    left join delivery_wickets w
        on b.match_id = w.match_id
       and b.over_id = w.over_id
       and b.ball_id = w.ball_id
       and b.innings_no = w.innings_no
    where coalesce(e.is_wide, 0) = 0
      and coalesce(e.is_no_ball, 0) = 0
    group by b.bowler
)

select
    p.player_name,
    s.deliveries,
    s.wickets,
    round(s.runs_conceded * 6.0 / s.deliveries, 2) as economy
from bowling_stats s
join player p
    on s.bowler = p.player_id
having s.deliveries >= 400
order by s.wickets desc, economy asc;

-- S3.
-- What are some of the parameters that should be focused on while selecting
-- the players?


/*
parameters to consider while selecting players for an ipl team

while selecting players for an ipl team, the focus should be on
their individual performance, consistency, role, and contribution
to the team's success.

important parameters to consider:
1. batting performance:
   total runs scored, batting average, strike rate, and consistency.
2. bowling performance:
   total wickets, bowling average, economy rate, and strike rate.
3. all-rounder performance:
   ability to contribute effectively with both batting and bowling.
4. fielding performance:
   number of catches, run-outs, and overall fielding contribution.
5. player consistency:
   performance across different matches and seasons rather than
   relying on a few outstanding performances.
6. venue performance:
   how well a player performs at different grounds and under
   different playing conditions.
7. experience:
   number of matches played and experience in high-pressure situations.
8. team contribution:
   ability to perform in winning matches and contribute to the
   team's overall success.
*/


-- S4.
-- Which players offer versatility in their skills and can contribute
-- effectively with both bat and ball? (can you visualize the data for the
-- same)


with batting as (
    select
        striker as player_id,
        sum(runs_scored) as total_runs
    from ball_by_ball
    group by striker
),

bowling as (
    select
        b.bowler as player_id,
        count(*) as total_wickets
    from ball_by_ball b
    join wicket_taken w
        on b.match_id = w.match_id
        and b.over_id = w.over_id
        and b.ball_id = w.ball_id
        and b.innings_no = w.innings_no
    where w.kind_out in (1, 2, 4, 6, 7, 8)
    group by b.bowler
),

matches_played as (
    select
        player_id,
        count(distinct match_id) as matches_played
    from player_match
    group by player_id
)

select
    p.player_name,
    coalesce(b.total_runs, 0) as total_runs,
    coalesce(w.total_wickets, 0) as total_wickets,
    coalesce(m.matches_played, 0) as matches_played
from player p
left join batting b
    on p.player_id = b.player_id
left join bowling w
    on p.player_id = w.player_id
left join matches_played m
    on p.player_id = m.player_id
where coalesce(b.total_runs, 0) > 0
  and coalesce(w.total_wickets, 0) > 0
order by total_runs desc, total_wickets desc;


-- S5.
-- Are there players whose presence positively influences the morale and
-- performance of the team? (justify your answer using visualization)

select
    p.player_name,
    t.team_name,
    count(distinct m.match_id) as matches_played,

    count(distinct case
        when m.match_winner = pm.team_id
        then m.match_id
    end) as matches_won,

    round(
        count(distinct case
            when m.match_winner = pm.team_id
            then m.match_id
        end) * 100.0 /
        count(distinct m.match_id), 2
    ) as win_percentage,

    count(distinct case
        when m.man_of_the_match = pm.player_id
        then m.match_id
    end) as man_of_the_match_awards

from player_match pm
join matches m
    on pm.match_id = m.match_id
join player p
    on pm.player_id = p.player_id
join team t
    on pm.team_id = t.team_id

where m.outcome_type = 1
  and m.match_winner is not null

group by
    p.player_id,
    p.player_name,
    t.team_id,
    t.team_name

having count(distinct m.match_id) >= 10

order by win_percentage desc, matches_won desc;

-- S6.
-- What would you suggest to RCB before going to the mega auction?


-- approach:
-- 1. considered rcb's past match performances, player contributions,
--    and overall team performance to identify areas for improvement.
-- 2. focused on batting strength, bowling performance, all-rounder
--    contributions, and player consistency.
-- 3. considered player performances across different venues and seasons.
-- 4. based on the analysis, identified the following recommendations.

-- recommendations:

-- 1. build a balanced squad
-- rcb should maintain a good balance between batsmen, bowlers,
-- and all-rounders instead of investing heavily in star batsmen.

-- 2. strengthen the bowling attack
-- prioritize consistent wicket-taking fast bowlers and quality
-- spinners to restrict opposition teams and defend competitive totals.

-- 3. invest in quality all-rounders
-- target players who can contribute with both bat and ball.
-- all-rounders provide flexibility in team combinations and
-- improve the overall balance of the squad.

-- 4. strengthen the middle order
-- focus on reliable middle-order batsmen who can handle pressure,
-- maintain scoring momentum, and finish matches effectively.

-- 5. prioritize consistency over individual performances
-- select players based on consistent performances across multiple
-- matches and seasons rather than a few outstanding innings.

-- 6. consider venue-wise performance
-- evaluate players based on their performances across different
-- venues and playing conditions to identify adaptable players.

-- 7. maintain a strong backup squad
-- build sufficient bench strength in every department to manage
-- injuries, poor form, and changes in playing conditions.


-- S7.
-- What do you think could be the factors contributing to the high-scoring
-- matches and the impact on viewership and team strategies


-- approach:
-- 1. considered factors such as batting performance, bowling performance,
--    venue conditions, and extra runs that could contribute to high-scoring matches.
-- 2. focused on how aggressive batting, boundary scoring, and bowling
--    inconsistencies can influence the overall match score.
-- 3. considered how high-scoring matches can affect audience interest
--    and influence team strategies.
-- 4. based on these factors, identified the following observations.

-- factors contributing to high-scoring matches:

-- 1. strong batting performances
-- aggressive batting, powerful hitting, and consistent boundary scoring
-- can contribute to higher team totals.
-- players with good strike rates can increase the scoring rate,
-- especially during the powerplay and death overs.

-- 2. batting-friendly pitch conditions
-- pitches that offer less assistance to bowlers can make it easier
-- for batsmen to score runs.
-- such conditions may result in higher totals and more competitive run chases.

-- 3. venue conditions
-- ground dimensions, pitch conditions, and outfield speed can influence
-- the number of runs scored.
-- some venues may favour batting more than others.

-- 4. bowling performance
-- inconsistent bowling, expensive spells, and poor line and length
-- can allow batting teams to score more runs.
-- lack of quality death-over bowling can also contribute to high-scoring matches.

-- 5. extra runs
-- wides, no-balls, and other extras increase the team's total score.
-- these additional runs can make a difference in high-scoring matches.

-- impact on viewership:-

-- higher audience interest
-- high-scoring matches can attract viewers because of aggressive
-- batting and frequent boundaries.

-- entertainment value
-- big sixes, close finishes, and exciting run chases can make
-- matches more entertaining.

-- audience engagement
-- competitive high-scoring matches can encourage greater audience
-- participation and interest in the tournament.

-- impact on team strategies:-

--  aggressive batting
-- teams may focus on faster scoring, particularly during
-- the powerplay and death overs.

-- stronger batting lineups
-- teams may prefer power hitters and reliable finishers
-- to achieve competitive totals.

-- improved bowling strategies
-- bowlers may focus on variations in pace, yorkers, and spin
-- to control the scoring rate.

-- better field placements
-- captains may adjust field settings and bowling combinations
-- according to match situations.

-- balanced team selection
-- teams need a combination of aggressive batsmen
-- and effective wicket-taking bowlers.



-- S8.
-- Analyze the impact of home-ground advantage on team performance and
-- identify strategies to maximize this advantage for RCB.


-- q8. analyze the impact of home-ground advantage on team performance
-- and identify strategies to maximize this advantage for rcb.

-- compare rcb's performance at home and other venues

select
    case
        when v.venue_name = 'M Chinnaswamy Stadium'
        then 'home'
        else 'other venues'
    end as venue_type,

    count(*) as total_matches,

    sum(case
        when m.outcome_type = 1 then 1
        else 0
    end) as matches_with_result,

    sum(case
        when m.outcome_type = 1
        and m.match_winner = 2 then 1
        else 0
    end) as matches_won,

    round(
        sum(case
            when m.outcome_type = 1
            and m.match_winner = 2 then 1
            else 0
        end) * 100.0 /
        nullif(sum(case
            when m.outcome_type = 1 then 1
            else 0
        end), 0), 2
    ) as win_percentage

from matches m
join venue v
    on m.venue_id = v.venue_id

where m.team_1 = 2
   or m.team_2 = 2

group by venue_type;


-- S9.
-- Come up with a visual and analytical analysis of the RCB's past season's
-- performance and potential reasons for them not winning a trophy.

-- season-wise performance of rcb

select
    s.season_year,
    count(*) as total_matches,

    sum(case
        when m.match_winner = 2 then 1
        else 0
    end) as matches_won,

    sum(case
        when m.match_winner is not null
        and m.match_winner <> 2 then 1
        else 0
    end) as matches_lost,

    sum(case
        when m.outcome_type = 2 then 1
        else 0
    end) as no_result,

    round(
        sum(case
            when m.match_winner = 2 then 1
            else 0
        end) * 100.0 /
        nullif(sum(case
            when m.match_winner is not null then 1
            else 0
        end), 0), 2
    ) as win_percentage

from matches m
join season s
    on m.season_id = s.season_id

where m.team_1 = 2
   or m.team_2 = 2

group by s.season_year
order by s.season_year;

-- S10.
-- How would you approach this problem, if the objective and subjective
-- questions weren't given?

/*

If the objective and subjective questions were not provided,
I would first try to understand the dataset, its structure,
and the overall purpose of the analysis.
I would explore the available tables and identify important
information related to RCB's matches, players, batting,
bowling, venues and toss decisions.
Based on the available data, I would frame my own questions
to understand the team's performance across different
seasons, identify the top-performing players, analyse
batting and bowling contributions, and find out which
factors might have affected match results.
I would then use SQL to explore the data, calculate relevant
metrics and identify trends and patterns.
I would use Excel to create suitable visualisations to make
the findings easier to understand.
Finally, I would connect the findings to identify RCB's
strengths and weaknesses and provide practical
recommendations for improving team performance and
player selection.
*/

-- S11.
-- In the "Match" table, some entries in the "Opponent_Team" column are
-- incorrectly spelled as "Delhi_Capitals" instead of "Delhi_Daredevils".
-- Write an SQL query to replace all occurrences of "Delhi_Capitals" with
-- "Delhi_Daredevils".

update team
set team_name = 'Delhi Daredevils'
where team_id = 6
and team_name = 'Delhi_Capitals';

select *
from team
where team_id = 6;

/* ===================================== END OF FILE ===================================== */
