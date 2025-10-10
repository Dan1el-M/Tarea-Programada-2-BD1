# main.py — FastAPI + SQL Server (SP) con credenciales inline
import pyodbc
from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

# ====== CONFIGURACIÓN (ajusta estos valores) =======================
DB_SERVER    = "localhost,1433"     # ej: "localhost,1433" o "MIHOST\\SQLEXPRESS"
DB_NAME      = "Tarea 2 BD1"
DB_USER      = "admin"
DB_PASSWORD  = "admin"
ODBC_DRIVER  = "ODBC Driver 17 for SQL Server"   # si usas 18, ver nota abajo
API_CORS_ORIGINS = ["http://localhost:5173"]     # Vite
# ===================================================================

def get_conn():
    # nota si usas Driver 18: agrega ;TrustServerCertificate=yes;Encrypt=no
    extra = ""
    if "ODBC Driver 18" in ODBC_DRIVER:
        extra = ";TrustServerCertificate=yes;Encrypt=no"
    conn_str = (
        f"DRIVER={{{{ {ODBC_DRIVER} }}}};"
        f"SERVER={DB_SERVER};DATABASE={DB_NAME};UID={DB_USER};PWD={DB_PASSWORD}{extra}"
    )
    # autocommit off para que SPs con transacción funcionen como esperan
    return pyodbc.connect(conn_str, autocommit=False)

def call_sp(conn, sp_name: str, in_params: dict, out_param: str = "outResultCode"):
    """
    Ejecuta un SP con parámetro OUTPUT entero (por defecto @outResultCode).
    Retorna (rows, code). Si el SP no hace SELECT, rows = [].
    """
    cur = conn.cursor()
    named = []
    values = []
    for k, v in (in_params or {}).items():
        named.append(f"@{k}=?")
        values.append(v)
    out = cur.var(pyodbc.SQL_INTEGER)
    named.append(f"@{out_param}=? OUTPUT")
    values.append(out)
    sql = f"EXEC {sp_name} " + ", ".join(named)
    cur.execute(sql, values)
    try:
        rows = cur.fetchall()
    except pyodbc.ProgrammingError:
        rows = []
    # Commit aquí para SPs que hagan DML internos (inserciones, etc.)
    conn.commit()
    return rows, int(out.value) if out.value is not None else 0

def get_error_text(conn, code: int) -> str:
    rows, _ = call_sp(conn, "dbo.SP_Error_Get", {"inCodigo": code})
    if rows:
        # (Id, Codigo, Descripcion)
        return rows[0][2]
    return f"Error {code}"

app = FastAPI(title="API Vacaciones")

# CORS para permitir llamadas desde tu Vite
app.add_middleware(
    CORSMiddleware,
    allow_origins=API_CORS_ORIGINS,
    allow_methods=["*"],
    allow_headers=["*"],
    allow_credentials=True,
)

@app.get("/")
def health():
    return {"ok": True, "service": "API Vacaciones"}

# ======================= MODELOS =======================
class LoginIn(BaseModel):
    username: str
    password: str

class EmpleadoIn(BaseModel):
    valorDocumentoIdentidad: str
    nombre: str
    idPuesto: int
    fechaContratacion: str  # 'YYYY-MM-DD'

class MovimientoIn(BaseModel):
    idTipoMovimiento: int
    monto: float
    username: str  # quien postea

# ===================== ENDPOINTS =======================

@app.post("/auth/login")
def login(body: LoginIn, request: Request):
    ip = request.client.host
    with get_conn() as conn:
        # Ajusta los nombres si tu SP usa otros parámetros (p. ej. @inUsername en vez de @Username)
        _, code = call_sp(conn, "dbo.SP_Login",
                          {"Username": body.username, "Password": body.password, "inIP": ip})
        if code != 0:
            raise HTTPException(400, detail=get_error_text(conn, code))
        return {"ok": True, "username": body.username}

@app.get("/empleados")
def listar_empleados(filtro: str | None = None):
    with get_conn() as conn:
        rows, code = call_sp(conn, "dbo.SP_ListarEmpleados", {"inFiltro": filtro or ""})
        if code != 0:
            raise HTTPException(400, detail=get_error_text(conn, code))
        cols = [
            "Id","ValorDocumentoIdentidad","Nombre","IdPuesto","NombrePuesto",
            "SalarioxHora","FechaContratacion","SaldoVacaciones","EsActivo"
        ]
        return [dict(zip(cols, r)) for r in rows]

@app.post("/empleados")
def insertar_empleado(body: EmpleadoIn):
    with get_conn() as conn:
        _, code = call_sp(conn, "dbo.SP_InsertarEmpleado", {
            "inValorDocumentoIdentidad": body.valorDocumentoIdentidad,
            "inNombre": body.nombre,
            "inIdPuesto": body.idPuesto,
            "inFechaContratacion": body.fechaContratacion
        })
        if code != 0:
            raise HTTPException(400, detail=get_error_text(conn, code))
        return {"ok": True}

@app.get("/empleados/{id_empleado}/movimientos")
def listar_movimientos(id_empleado: int):
    with get_conn() as conn:
        rows, code = call_sp(conn, "dbo.SP_ListarMovimientosPorEmpleado", {"inIdEmpleado": id_empleado})
        if code != 0:
            raise HTTPException(400, detail=get_error_text(conn, code))
        cols = ["IdMovimiento","Fecha","IdTipoMovimiento","TipoMovimiento",
                "Monto","NuevoSaldo","PostByUser","PostInIP","PostTime"]
        return [dict(zip(cols, r)) for r in rows]

@app.post("/empleados/{id_empleado}/movimientos")
def insertar_movimiento(id_empleado: int, body: MovimientoIn, request: Request):
    ip = request.client.host
    with get_conn() as conn:
        _, code = call_sp(conn, "dbo.SP_InsertarMovimiento", {
            "inIdEmpleado": id_empleado,
            "inIdTipoMovimiento": body.idTipoMovimiento,
            "inMonto": body.monto,
            "inUserName": body.username,  # así lo definimos en el SP
            "inIP": ip
        })
        if code != 0:
            raise HTTPException(400, detail=get_error_text(conn, code))
        return {"ok": True}
