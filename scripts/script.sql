-- 1. Deals as points → deals_points.csv

-- One row per active deal, with its location and post link (for the deals map and the Spin app).

select f.restaurant_name, f.offer_type, f.item, f.value, f.conditions, f.valid_until,
       f.is_chain_deal, f.lat, f.lon,
       (select p.permalink
          from analytics.stg_deals s
          join raw_ig_posts p
            on s.source_type = 'instagram' and p.post_id = s.source_id
         where s.restaurant_id = f.restaurant_id and s.offer_type = f.offer_type
         order by s.extracted_at desc
         limit 1) as post_link
from analytics.fct_active_deals f;

-- 2. Deals per restaurant → deals_by_restaurant.csv

select
  f.restaurant_id,
  f.restaurant_name,
  f.lat,
  f.lon,
  count(*)                                              as deal_count,
  mode() within group (order by f.offer_type)           as main_deal_type,
  string_agg(distinct f.offer_type, ', ')               as deal_types,
  count(*) filter (where f.offer_type = 'FREE_ITEM')    as free_items,
  count(*) filter (where f.offer_type = 'HAPPY_HOUR')   as happy_hours,
  count(*) filter (where f.offer_type = 'PERCENT_OFF')  as percent_off,
  count(*) filter (where f.offer_type = 'BOGO')         as bogo,
  (array_agg(
     trim(coalesce(f.item, '') || ' ' || coalesce(f.value, ''))
     order by f.valid_until desc nulls last))[1]       as example_deal,
  bool_or(f.is_chain_deal)                              as is_chain_deal,
  (select p.permalink
     from analytics.stg_deals s
     join raw_ig_posts p
       on s.source_type = 'instagram' and p.post_id = s.source_id
    where s.restaurant_id = f.restaurant_id
    order by s.extracted_at desc
    limit 1)                                            as post_link
from analytics.fct_active_deals f
group by f.restaurant_id, f.restaurant_name, f.lat, f.lon
order by deal_count desc;


-- 3. Deal stats for the restaurant file → deals_bbf.csv

-- One row per Back Bay/Fenway restaurant, joined into citywide_public by build_citywide.py (for the deal chart).


select r.license_key,
       count(s.deal_id) filter (where s.extracted_at >= now() - interval '30 days') as deals_30d,
       coalesce(bool_or(s.offer_type = 'HAPPY_HOUR'), false)                       as has_happy_hour,
       mode() within group (order by s.offer_type)                                as main_deal_type
from dim_restaurants r
left join analytics.stg_deals s on s.restaurant_id = r.restaurant_id
where r.verified <> 'no'
group by r.license_key;