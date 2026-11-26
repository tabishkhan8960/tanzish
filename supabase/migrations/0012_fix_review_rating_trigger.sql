-- Fix: hiding a product's only published review (or creating a review as
-- Hidden on a product with no published reviews) failed with
--   null value in column "rating_avg" of relation "products" violates not-null constraint
-- because AVG() over zero published reviews is NULL and only the DELETE
-- branch of the trigger wrapped it in COALESCE.
--
-- Also recalculates the previous product when a review is moved to a
-- different product, so its rating doesn't keep counting the moved review.

CREATE OR REPLACE FUNCTION update_product_rating()
RETURNS TRIGGER AS $$
DECLARE
  v_product_id uuid;
BEGIN
  FOR v_product_id IN
    SELECT DISTINCT pid FROM (
      SELECT CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN NEW.product_id END AS pid
      UNION ALL
      SELECT CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN OLD.product_id END
    ) ids
    WHERE pid IS NOT NULL
  LOOP
    UPDATE products
    SET
      rating_avg = COALESCE((SELECT ROUND(AVG(rating)::numeric, 1) FROM product_reviews WHERE product_id = v_product_id AND status = 'Published'), 0),
      rating_count = (SELECT COUNT(*) FROM product_reviews WHERE product_id = v_product_id AND status = 'Published')
    WHERE id = v_product_id;
  END LOOP;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql;
