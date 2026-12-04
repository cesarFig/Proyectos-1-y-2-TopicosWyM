# Comparación con el ejemplo de clase (plataforma-entregas)

La arquitectura es la misma. Hay un adaptador `RecomendadorSklearn` sobre un
Pipeline de scikit-learn, reglas que filtran el ranking, estrategias que arman
el plan y una vista que valida y ensambla el JSON. Lo que cambia es el problema.
En clase el modelo elige entre **4 clases** de medio de entrega (bicicleta,
moto, camioneta, dron) y las reglas son de **imposibilidad física**: un dron no
carga 3 kg, una bicicleta no va 30 km, nada que no sea camioneta lleva
refrigerado y el dron no vuela de noche ni con lluvia. Aquí el modelo elige
entre **3 clases ordenadas** de nivel de cuidado (estándar < frágil <
especial), y las reglas no hablan de lo que un vehículo puede hacer sino del
**riesgo del producto**. Un florero de vidrio se rompe en moto, el agua se
derrama en caminos rurales, las flores delicadas (principal o secundaria) se
deshidratan con calor y distancia, y un jarrón de vidrio de más de 85 cm se
vuelca en una camioneta compartida. Como los niveles están ordenados, una
corrección por reglas casi siempre **sube** el cuidado al siguiente nivel
posible del ranking (estándar → frágil, o frágil → especial). En clase, en
cambio, descartar el dron puede llevar a cualquier otro medio. Por eso tiene
sentido guardar en `Envio` si hubo corrección y la `confianza` del nivel final.
El respaldo también cambia de sentido. En clase, si ningún medio pasa las
reglas se usa **"camioneta"**, porque es la que no tiene límites prácticos.
Aquí se usa **"especial"**, el nivel más seguro: cuidar de más una flor cuesta
entre $80 y $180, mientras que cuidarla de menos arruina el arreglo. Por
último, este proyecto agrega lo que el ejemplo de clase no tenía: persistencia
(catálogo `Arreglo` y registro `Envio` con folio), endpoints de consulta y un
cliente Flutter que solo consume JSON.
