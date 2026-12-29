import Foundation
import SceneKit

// Original lightweight tapered geometry: curved cross-sections and cloth pleats.
// Small meshes with smooth normals; no expensive physics engine or simulated collisions.
enum AvatarMesh {
    private static func vector(_ x:Double,_ y:Double,_ z:Double)->SCNVector3{SCNVector3Make(CGFloat(x),CGFloat(y),CGFloat(z))}
    private static func geometry(_ vertices:[SCNVector3],_ normals:[SCNVector3],_ indices:[Int32])->SCNGeometry {
        let data=indices.withUnsafeBufferPointer{Data(buffer:$0)}
        let mesh=SCNGeometry(sources:[SCNGeometrySource(vertices:vertices),SCNGeometrySource(normals:normals)],elements:[SCNGeometryElement(data:data,primitiveType:.triangles,primitiveCount:indices.count/3,bytesPerIndex:4)])
        return mesh
    }
    static func hair(length:Double,radius:Double,curve:Double)->SCNGeometry{
        let rows=14, sides=14
        var v:[SCNVector3]=[],n:[SCNVector3]=[],idx:[Int32]=[]
        for row in 0...rows {
            let t=Double(row)/Double(rows)
            let taper=max(0.025,pow(1-t,0.55)*(0.79+0.22*sin(t*Double.pi)))
            let x=curve*t*t
            let z=0.13*sin(Double.pi*t)-0.08*t
            for col in 0..<sides {
                let a=Double(col)/Double(sides)*2*Double.pi
                v.append(vector(x+radius*taper*cos(a),-length*t,z+radius*taper*0.63*sin(a)))
                n.append(vector(cos(a),0.12,sin(a)))
            }
        }
        for row in 0..<rows {for col in 0..<sides {
            let a=Int32(row*sides+col),b=Int32(row*sides+(col+1)%sides),c=a+Int32(sides),d=b+Int32(sides)
            idx += [a,b,c,b,d,c]
        }}
        return geometry(v,n,idx)
    }
    static func clothPanel(index:Int,count:Int)->SCNGeometry {
        let rows=8,cols=8
        var v:[SCNVector3]=[],n:[SCNVector3]=[],idx:[Int32]=[]
        let span=2*Double.pi/Double(count),center=span*Double(index)
        for row in 0...rows {
            let t=Double(row)/Double(rows)
            for col in 0...cols {
                let u=Double(col)/Double(cols)
                let angle=center+(u-0.5)*span*1.06
                let pleat=0.047*sin(u*Double.pi*2)*t
                let r=0.38+0.38*t+pleat
                v.append(vector(r*cos(angle),-0.65*t,r*sin(angle)))
                n.append(vector(cos(angle),0.47,sin(angle)))
            }
        }
        for row in 0..<rows {for col in 0..<cols {
            let a=Int32(row*(cols+1)+col),b=a+1,c=a+Int32(cols+1),d=c+1
            idx += [a,b,c,b,d,c]
        }}
        return geometry(v,n,idx)
    }
}
