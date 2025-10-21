# main.py — FastAPI + SQL Server (SP) con credenciales inline
import pyodbc
from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field, conint, constr
from typing import Annotated
from datetime import datetime

# ====== CONFIGURACIÓN (ajusta estos valores) =======================
DB_SERVER    = "25.4.109.245,1433"     # ej: "localhost,1433" o "MIHOST\\SQLEXPRESS"
DB_NAMEBD    = "Tarea 2 BD1"
DB_USER      = "admin"
DB_PASSWORD  = "admin"
ODBC_DRIVER  = "ODBC Driver 17 for SQL Server"   # si usas 18, ver nota abajo
API_CORS_ORIGINS = ["http://localhost:5173"]     # Vite
# ===================================================================

def get_db_connection():
    connection_string = (
        f'DRIVER={{ODBC Driver 17 for SQL Server}};'
        f'SERVER={DB_SERVER};'
        f'DATABASE={DB_NAMEBD};'
        f'UID={DB_USER};'
        f'PWD={DB_PASSWORD}'
    )
    return pyodbc.connect(connection_string)

app = FastAPI(title="API Vacaciones")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
# ---------- helpers de ejecución con OUTPUT ----------
def exec_sp_with_rows(conn, sql, params):
    cur = conn.cursor()
    cur.execute(sql, params)
    # primer resultset (filas)
    cols = [c[0] for c in cur.description] if cur.description else []
    rows = [dict(zip(cols, r)) for r in cur.fetchall()]
    # segundo resultset (código)
    if not cur.nextset() or not cur.description:
        raise HTTPException(500, "SP no devolvió código")
    rc = cur.fetchone()[0]
    return rows, rc

def exec_sp_rc(conn, sql, params):
    cur = conn.cursor()
    cur.execute(sql, params)
    rc = None
    while True:
        if cur.description:
            cols = [c[0].lower() for c in cur.description]
            if len(cols) == 1 and cols[0] == "rc":
                rc = cur.fetchone()[0]
                break
            else:
                cur.fetchall()  # descarta p.ej. SCOPE_IDENTITY()
        if not cur.nextset():
            break
    if rc is None:
        raise HTTPException(500, "SP no devolvió código")
    conn.commit()
    return rc


def normalize_date(s: str) -> str:
    if not s:
        raise HTTPException(400, detail="Fecha de contratación requerida.")
    for fmt in ("%Y-%m-%d", "%d/%m/%Y", "%m/%d/%Y"):
        try:
            return datetime.strptime(s, fmt).strftime("%Y-%m-%d")
        except ValueError:
            continue
    raise HTTPException(400, detail="Formato de fecha inválido. Use YYYY-MM-DD o DD/MM/YYYY.")

def get_error_text(conn: pyodbc.Connection, code: int) -> str:
    """
    Devuelve el texto descriptivo asociado a un código de error (por ejemplo, 50001)
    desde la tabla DBError. Si no se encuentra, retorna un mensaje genérico.
    """
    try:
        with conn.cursor() as cursor:
            cursor.execute("SELECT TextoError FROM dbo.DBError WHERE CodigoError = ?", code)
            row = cursor.fetchone()
            if row and row[0]:
                return row[0]
            else:
                return f"Error desconocido (código {code})"
    except Exception as e:
        return f"Error al consultar descripción del código {code}: {e}"

@app.get("/")
def health():
    return {"ok": True, "service": "API R"}


# ---------- listar (con filtro opcional) ----------
@app.get("/empleados")
def empleados_list(filtro: str = ""):
    with get_db_connection() as conn:
        sql = """
        DECLARE @rc INT;
        EXEC dbo.SP_ListarEmpleados
             @inFiltro = ?,
             @outResultCode = @rc OUTPUT;
        SELECT @rc AS rc;
        """
        rows, rc = exec_sp_with_rows(conn, sql, (filtro,))
        if rc != 0:
            raise HTTPException(400, f"SP_ListarEmpleados retornó {rc}")
        return rows

# ---------- consultar por id ----------
@app.get("/empleados/{id_empleado}")
def empleados_get(id_empleado: int):
    with get_db_connection() as conn:
        sql = """
        DECLARE @rc INT;
        EXEC dbo.SP_ConsultarEmpleado
             @inIdEmpleado = ?,
             @outResultCode = @rc OUTPUT;
        SELECT @rc AS rc;
        """
        rows, rc = exec_sp_with_rows(conn, sql, (id_empleado,))
        if rc != 0:
            raise HTTPException(404, f"No encontrado (rc={rc})")
        return rows[0] if rows else {}
    

@app.get("/puestos")
def listar_puestos():
    with get_db_connection() as conn:
        cur = conn.cursor()
        cur.execute("SELECT Id, Nombre FROM dbo.Puesto ORDER BY Nombre ASC;")
        return [{"id": r[0], "nombre": r[1]} for r in cur.fetchall()]


# ======================= PARAMETROS =======================
class LoginIn(BaseModel):
    username: str
    password: str

class MovimientoIn(BaseModel):
    idTipoMovimiento: int
    monto: float
    username: str  # quien postea


# --- Insertar movimiento de vacaciones ---     //////////////////////////      Isertado acá 
class MovimientoCreate(BaseModel):
    idTipoMovimiento: int
    monto: float
    username: str  # quien postea

class SolicitudVacaciones(BaseModel):
    idEmpleado: int
    fechaInicio: str  # 'YYYY-MM-DD'
    fechaFin: str    # 'YYYY-MM-DD'
    username: str    # quien postea

class EmpleadoIn(BaseModel):
    valorDocumentoIdentidad: Annotated[int, Field(strict=True, ge=1, description="Solo números positivos")]
    nombre: Annotated[
        str,
        Field(
            strip_whitespace=True,
            min_length=1,
            pattern=r"^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ ]+$",
            description="Solo letras y espacios"
        ),
    ]
    idPuesto: Annotated[int, Field(strict=True, ge=1, description="Id de puesto válido")]
    
class EmpleadoUpdate(BaseModel):
    empleadoId: int
    valorDocumentoIdentidad: int
    nombre: str
    idPuesto: int
    userId: int = 1  # si aún no manejas sesión, deja 1

# ===================== ENDPOINTS =======================

@app.post("/login")
async def login(body: LoginIn):
    try:
        conexion = get_db_connection()
        ejecutar = conexion.cursor()
        ip = "127.0.0.1"  # o usa request.client.host si quieres hacerlo dinámico

        sql = """
        DECLARE @uid INT, @rc INT, @tiempo INT;
        EXEC dbo.SP_Login
            @Username = ?, @Password = ?, @IP = ?,
            @UserId = @uid OUTPUT, @CodigoError = @rc OUTPUT, @TiempoRestante = @tiempo OUTPUT;
        SELECT @uid AS uid, @rc AS rc, @tiempo AS tiempo;
        """
        ejecutar.execute(sql, (body.username, body.password, ip))
        row = ejecutar.fetchone()

        if not row:
            raise HTTPException(status_code=500, detail="Sin respuesta de SP_Login")

        uid, rc, tiempo = row.uid, row.rc, row.tiempo
        conexion.commit()

        mensajes = {
            0: "Login exitoso",
            50001: "Usuario no existe",
            50002: "Contraseña incorrecta",
            50003: f"(“Demasiados intentos de login, intente de nuevo dentro de {tiempo} minutos",
            50008: "Error interno en la base de datos",
        }
        mensaje = mensajes.get(rc, f"Error desconocido ({rc})")

        if rc != 0:
            raise HTTPException(status_code=400, detail=mensaje)

        return {"success": True, "message": mensaje, "userId": uid}



    except HTTPException:
        raise
    except Exception as error:
        print(f'Error logear: {error}')
        raise HTTPException(status_code=500, detail='Error interno del servidor')
    finally:
        if 'ejecutar' in locals():
            ejecutar.close()
        if 'conexion' in locals():
            conexion.close()

 # ---------- insertar ----------
@app.post("/empleados")
def insertar_empleado(body: EmpleadoIn):
    with get_db_connection() as conn:
        sql = """
        DECLARE @rc INT;
        EXEC dbo.SP_InsertarEmpleado
             @inValorDocumentoIdentidad = ?,
             @inNombre                  = ?,
             @inIdPuesto                = ?,
             @outResultCode             = @rc OUTPUT;
        SELECT @rc AS rc;
        """
        rc = exec_sp_rc(conn, sql, (
            body.valorDocumentoIdentidad,
            body.nombre,
            body.idPuesto,
        ))
        if rc != 0:
            # usa tu tabla DBErrors para texto amigable
            raise HTTPException(400, detail=get_error_text(conn, rc))
        return {"ok": True}

# ---------- actualizar ----------
@app.put("/empleados/{id_empleado}")
def empleados_update(id_empleado: int, body: EmpleadoUpdate, request: Request):
    with get_db_connection() as conn:
        ip = request.client.host or "127.0.0.1"
        sql = """
        DECLARE @rc INT;
        EXEC dbo.SP_ActualizarEmpleado
             @inEmpleadoId = ?,
             @inValorDocumentoIdentidad = ?,
             @inNombre = ?,
             @inIdPuesto = ?,
             @inUserId = ?,
             @inIP = ?,
             @outResultCode = @rc OUTPUT;
        SELECT @rc AS rc;
        """
        rc = exec_sp_rc(conn, sql, (
            id_empleado,
            body.valorDocumentoIdentidad,
            body.nombre,
            body.idPuesto,
            body.userId,
            ip
        ))
        if rc != 0:
            raise HTTPException(400, f"SP_ActualizarEmpleado retornó {rc}")
        return {"ok": True}

# ---------- borrado lógico ----------
@app.delete("/empleados/{id_empleado}")
def empleados_delete(id_empleado: int, request: Request, confirm: bool = True):
    """
    Si confirm=True -> ejecuta SP_BorrarEmpleadoLogico (evento 10)
    Si confirm=False -> solo registra intento de borrado (evento 9)
    """
    ip = request.client.host or "127.0.0.1"
    user_name = "admin"  # o tu variable de sesión real (Username en tabla Usuario)

    with get_db_connection() as conn:
        cur = conn.cursor()

        # 🧩 Si el usuario CANCELA (confirm=False)
        if not confirm:
            # Obtenemos info del empleado para construir JSON
            cur.execute("""
                SELECT e.ValorDocumentoIdentidad, e.Nombre, p.Nombre AS Puesto, e.SaldoVacaciones
                FROM dbo.Empleado e
                JOIN dbo.Puesto p ON p.Id = e.IdPuesto
                WHERE e.Id = ?
            """, id_empleado)
            row = cur.fetchone()
            if not row:
                return {"ok": True, "msg": "Empleado no encontrado para bitácora"}

            descr = (
                f'{{"doc":{row.ValorDocumentoIdentidad},'
                f'"nombre":"{row.Nombre}",'
                f'"puesto":"{row.Puesto}",'
                f'"saldoVac":{row.SaldoVacaciones}}}'
            )

            # Registrar intento de borrado (evento 9)
            cur.execute("""
                DECLARE @rc INT;
                EXEC dbo.SP_Bitacora_Add
                    @inIdTipoEvento = 9,
                    @inDescripcion  = ?,
                    @inUserName     = ?,
                    @inIP           = ?,
                    @outResultCode  = @rc OUTPUT;
                SELECT @rc;
            """, (descr, user_name, ip))
            rc = cur.fetchone()[0]
            conn.commit()

            return {"ok": True, "evento": 9, "rc": rc}

        # 🧩 Si el usuario CONFIRMA (confirm=True)
        cur.execute("""
            DECLARE @rc INT;
            EXEC dbo.SP_BorrarEmpleadoLogico
                @inIdEmpleado   = ?,
                @inUsuario      = ?,
                @inIP           = ?,
                @outResultCode  = @rc OUTPUT;
            SELECT @rc AS rc;
        """, (id_empleado, user_name, ip))
        rc = cur.fetchone()[0]
        conn.commit()

    if rc != 0:
        raise HTTPException(400, detail=f"SP_BorrarEmpleadoLogico retornó {rc}")

    return {"ok": True, "id": id_empleado, "evento": 10, "rc": rc}



#----------- Moviemientos de Vacaciones ----------

# --- Listar movimientos de un empleado ---
@app.get("/empleados/{id_empleado}/movimientos")
def movimientos_list(id_empleado: int):
    with get_db_connection() as conn:
        sql = """
        DECLARE @rc INT;
        EXEC dbo.SP_ListarMovimientosPorEmpleado
             @inIdEmpleado = ?,
             @outResultCode = @rc OUTPUT;
        SELECT @rc AS rc;
        """
        rows, rc = exec_sp_with_rows(conn, sql, (id_empleado,))
        if rc != 0:
            # opcional: mensaje amistoso desde tabla Error/DBErrors
            raise HTTPException(400, detail=get_error_text(conn, rc))
        return rows


@app.post("/empleados/{id_empleado}/movimientos")
def movimientos_insert(id_empleado: int, body: MovimientoCreate, request: Request):
    with get_db_connection() as conn:
        ip = request.client.host or "127.0.0.1"
        sql = """
        DECLARE @rc INT;
        EXEC dbo.SP_InsertarMovimiento
             @inIdEmpleado      = ?,
             @inIdTipoMovimiento= ?,
             @inMonto           = ?,
             @inUserName        = ?,
             @inIP              = ?,
             @outResultCode     = @rc OUTPUT;
        SELECT @rc AS rc;
        """
        rc = exec_sp_rc(conn, sql, (id_empleado, body.idTipoMovimiento, body.monto, body.username, ip))
        if rc != 0:
            raise HTTPException(400, detail=get_error_text(conn, rc))
        return {"ok": True}
    
#este aun no se usa pero lo dejo listo (me los recomendo chatgpt)
@app.get("/tipos-movimiento")
def listar_tipos_movimiento():
    with get_db_connection() as conn:
        cur = conn.cursor()
        cur.execute("SELECT Id, Nombre, TipoAccion FROM dbo.TipoMovimiento ORDER BY Nombre ASC;")
        return [{"id": r[0], "nombre": r[1], "tipoAccion": r[2]} for r in cur.fetchall()]


