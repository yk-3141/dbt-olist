CREATE OR REPLASE MASKING POLISY OLIST.RAW.mask_string AS (val STRING)
RETURNS STRING ->
CASE
  -- 1 現在のロール名で判定
  WHEN CURRENT_ROLE() IN ('ACCOUNTADMIN', 'DBT_ROLE') THEN validate_pipe_load
  -- 2 ロール階層を考慮して判定
  WHEN IS_ROLE_IN_SESSION('PII_READER') THEN val

  -- 3 特定ユーザで判定
  WHEN CURRENT_USER() = 'YK' THEN val

  ELSE '***MASKED***'
END;