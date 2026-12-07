-- WattWatch: Smart City Energy Analysis (MySQL 8+)
CREATE DATABASE IF NOT EXISTS wattwatch;
USE wattwatch;
CREATE TABLE energy (
  MeterID VARCHAR(10), Zone VARCHAR(20), ConsumerType VARCHAR(20), Date DATE,
  EnergyConsumed_kWh DECIMAL(10,2), PeakUsage_kWh DECIMAL(10,2),
  OutageMinutes INT, MeterStatus VARCHAR(10), TariffRate DECIMAL(5,2)
);
-- Load SmartCityEnergy.csv with Workbench: Table Data Import Wizard (into table energy)

-- 1. Total and average daily energy consumption by zone
SELECT Zone, ROUND(SUM(DayTotal),2) AS Total_kWh, ROUND(AVG(DayTotal),2) AS Avg_Daily_kWh
FROM (SELECT Zone, Date, SUM(EnergyConsumed_kWh) AS DayTotal FROM energy GROUP BY Zone, Date) d
GROUP BY Zone ORDER BY Total_kWh DESC;
/* Result:
   Zone  Total_kWh  Avg_Daily_kWh
Central 1089198.02        2984.10
  North  984800.81        2698.08
   East  782250.22        2143.15
  South  730018.71        2000.05
   West  659141.27        1805.87
*/

-- 2. Top 5 consumers within each consumer type
SELECT ConsumerType, MeterID, Zone, Total_kWh, rnk
FROM (SELECT ConsumerType, MeterID, Zone, ROUND(SUM(EnergyConsumed_kWh),2) AS Total_kWh,
      ROW_NUMBER() OVER (PARTITION BY ConsumerType ORDER BY SUM(EnergyConsumed_kWh) DESC) AS rnk
      FROM energy GROUP BY ConsumerType, MeterID, Zone) t
WHERE rnk <= 5 ORDER BY ConsumerType, rnk;
/* Result:
ConsumerType MeterID    Zone  Total_kWh  rnk
  Commercial  SM0127   South   46527.95    1
  Commercial  SM0030 Central   42080.07    2
  Commercial  SM0180 Central   40831.26    3
  Commercial  SM0122   South   39958.84    4
  Commercial  SM0075 Central   35388.20    5
  Industrial  SM0089    West  157938.76    1
  Industrial  SM0200 Central  138361.50    2
  Industrial  SM0100 Central  137673.22    3
  Industrial  SM0090 Central  132250.60    4
  Industrial  SM0131   North  117937.19    5
 Residential  SM0070 Central   13352.12    1
 Residential  SM0115 Central   12322.99    2
 Residential  SM0125 Central   11296.42    3
 Residential  SM0160 Central   10309.38    4
 Residential  SM0140 Central    9822.55    5
*/

-- 3. Monthly consumption trend across zones
SELECT DATE_FORMAT(Date,'%Y-%m') AS Month_, Zone, ROUND(SUM(EnergyConsumed_kWh),2) AS Total_kWh
FROM energy GROUP BY DATE_FORMAT(Date,'%Y-%m'), Zone ORDER BY Month_, Zone;
/* Result (first 15 rows):
 Month_    Zone  Total_kWh
2025-01 Central   78894.63
2025-01    East   57040.91
2025-01   North   72187.49
2025-01   South   53329.18
2025-01    West   48042.50
2025-02 Central   73069.97
2025-02    East   52153.90
2025-02   North   65657.93
2025-02   South   48837.19
2025-02    West   44578.65
2025-03 Central   89326.25
2025-03    East   64188.29
2025-03   North   80366.90
2025-03   South   59479.37
2025-03    West   53773.28
*/

-- 4. Average cost per zone (Rs)
SELECT Zone, ROUND(AVG(EnergyConsumed_kWh*TariffRate),2) AS Avg_Cost_Per_Reading,
ROUND(SUM(EnergyConsumed_kWh*TariffRate),2) AS Total_Cost
FROM energy GROUP BY Zone ORDER BY Avg_Cost_Per_Reading DESC;
/* Result:
   Zone  Avg_Cost_Per_Reading  Total_Cost
Central                570.99  8336514.58
  North                533.99  7796292.53
   East                414.84  6056661.72
  South                398.93  5824344.36
   West                345.64  5046317.77
*/

-- 5. Meters with the most faults or outages
SELECT MeterID, Zone,
SUM(CASE WHEN MeterStatus='Faulty' THEN 1 ELSE 0 END) AS Fault_Days,
SUM(CASE WHEN OutageMinutes>0 THEN 1 ELSE 0 END) AS Outage_Days,
SUM(OutageMinutes) AS Outage_Minutes
FROM energy GROUP BY MeterID, Zone ORDER BY Fault_Days+Outage_Days DESC, Outage_Minutes DESC LIMIT 10;
/* Result:
MeterID Zone  Fault_Days  Outage_Days  Outage_Minutes
 SM0123 East          23           48            4596
 SM0018 East          20           47            4273
 SM0118 East          31           36            3672
 SM0008 East          24           42            3948
 SM0173 East          31           35            3163
 SM0103 East          28           36            3070
 SM0013 East          23           38            3645
 SM0158 East          19           42            3513
 SM0098 East          22           38            3851
 SM0113 East          23           37            3410
*/

-- 6. Least efficient zones (usage rank + outage rank, lower score = worse)
SELECT Zone, Total_kWh, Outage_Events, Outage_Minutes,
RANK() OVER (ORDER BY Total_kWh DESC) + RANK() OVER (ORDER BY Outage_Events DESC) AS Inefficiency_Score
FROM (SELECT Zone, ROUND(SUM(EnergyConsumed_kWh),2) AS Total_kWh,
      SUM(CASE WHEN OutageMinutes>0 THEN 1 ELSE 0 END) AS Outage_Events,
      SUM(OutageMinutes) AS Outage_Minutes FROM energy GROUP BY Zone) z
ORDER BY Inefficiency_Score, Outage_Events DESC;
/* Result:
   Zone  Total_kWh  Outage_Events  Outage_Minutes  Inefficiency_Score
Central 1089198.02            737           69437                   3
   East  782250.22           1352          125660                   4
  North  984800.81            442           41173                   6
   West  659141.27            504           48313                   8
  South  730018.71            356           33063                   9
*/

-- 7. Peak usage: weekdays vs weekends
SELECT ConsumerType,
CASE WHEN DAYOFWEEK(Date) IN (1,7) THEN 'Weekend' ELSE 'Weekday' END AS Day_Type,
ROUND(AVG(PeakUsage_kWh),2) AS Avg_Peak_kWh, ROUND(MAX(PeakUsage_kWh),2) AS Max_Peak_kWh
FROM energy GROUP BY ConsumerType, Day_Type ORDER BY ConsumerType, Day_Type;
/* Result:
ConsumerType Day_Type  Avg_Peak_kWh  Max_Peak_kWh
  Commercial  Weekday          7.96         25.63
  Commercial  Weekend          6.39         17.36
  Industrial  Weekday         23.89         69.35
  Industrial  Weekend         16.74         38.74
 Residential  Weekday          1.73          6.19
 Residential  Weekend          2.00          6.81
*/
