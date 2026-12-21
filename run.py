import sys
import duckdb

con = duckdb.connect("zippto.duckdb")
sql = open(sys.argv[1], encoding="utf-8").read()
for statement in con.extract_statements(sql):
    result = con.sql(statement.query)
    if result is not None:
        print(result)