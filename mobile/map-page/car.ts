import maplibregl, { CustomLayerInterface, CustomRenderMethodInput, Map as CityMap } from 'maplibre-gl';
// @ts-ignore The model of the car is shared with the iPhone app and the advert.
import { makeCar as untypedCar, THREE as Three } from '../../design/car.js';
import type { Coordinate } from '../src/map/types';

const THREE: any = Three;
const makeCar: (colour: string) => any = untypedCar;

/** The driver's car as a 3D model on the map, about as large on the screen at every distance. */
export class CarLayer implements CustomLayerInterface {
  id = 'car';
  type = 'custom' as const;
  renderingMode = '3d' as const;
  isShown = false;
  private at: Coordinate = { latitude: 0, longitude: 0 };
  private heading = 0;
  private colour = '';
  private car = makeCar('sun');
  private scene = new THREE.Scene();
  private camera = new THREE.Camera();
  private renderer?: any;
  private map?: CityMap;

  constructor() {
    this.scene.add(this.car);
    // The map's camera tells three.js nothing about where the eye is, so shiny paint would only look grey.
    const matt = new globalThis.Map<any, any>();
    this.car.traverse((part: any) => {
      const shiny = part.material;
      if (!shiny?.isMeshStandardMaterial) return;
      if (!matt.has(shiny)) matt.set(shiny, new THREE.MeshLambertMaterial({ color: shiny.color }));
      part.material = matt.get(shiny);
    });
    this.car.userData.paint = matt.get(this.car.userData.paint);
    this.scene.add(new THREE.HemisphereLight(0xffffff, 0x8fa3c4, 2.6));
    const sun = new THREE.DirectionalLight(0xffffff, 2.8);
    sun.position.set(-4, 9, 5);
    this.scene.add(sun);
    const shade = document.createElement('canvas');
    shade.width = shade.height = 64;
    const pen = shade.getContext('2d')!;
    const soft = pen.createRadialGradient(32, 32, 8, 32, 32, 32);
    soft.addColorStop(0, 'rgba(0,10,40,.55)');
    soft.addColorStop(1, 'rgba(0,10,40,0)');
    pen.fillStyle = soft;
    pen.fillRect(0, 0, 64, 64);
    const shadow = new THREE.Mesh(new THREE.PlaneGeometry(3.4, 6),
      new THREE.MeshBasicMaterial({ map: new THREE.CanvasTexture(shade), transparent: true, depthWrite: false }));
    shadow.rotation.x = -Math.PI / 2;
    shadow.position.y = 0.03;
    this.scene.add(shadow);
    this.car.add(shadow);
  }

  paint(colour: string) {
    if (colour === this.colour) return;
    this.colour = colour;
    this.car.userData.paint?.color.set(colour);
  }

  moveTo(at: Coordinate, heading: number) {
    this.at = at;
    this.heading = heading;
    this.map?.triggerRepaint();
  }

  onAdd(map: CityMap, gl: WebGL2RenderingContext) {
    this.map = map;
    this.renderer = new THREE.WebGLRenderer({ canvas: map.getCanvas(), context: gl, antialias: true });
    this.renderer.autoClear = false;
  }

  render(_gl: WebGLRenderingContext | WebGL2RenderingContext, input: CustomRenderMethodInput) {
    if (!this.isShown || !this.map || !this.renderer) return;
    const place = maplibregl.MercatorCoordinate.fromLngLat([this.at.longitude, this.at.latitude], 0);
    // True to size up close, and larger than life further away.
    const metresPerPixel = (40_075_016 * Math.cos((this.at.latitude * Math.PI) / 180)) / (512 * 2 ** this.map.getZoom());
    const size = place.meterInMercatorCoordinateUnits() * Math.max(1.5, (metresPerPixel * 58) / 4.4);
    const model = new THREE.Matrix4().makeTranslation(place.x, place.y, place.z)
      .scale(new THREE.Vector3(size, -size, size))
      .multiply(new THREE.Matrix4().makeRotationX(Math.PI / 2))
      // The model looks towards +z, which is south here.
      .multiply(new THREE.Matrix4().makeRotationY(Math.PI - (this.heading * Math.PI) / 180));
    this.camera.projectionMatrix = new THREE.Matrix4().fromArray(input.defaultProjectionData.mainMatrix as any).multiply(model);
    this.renderer.resetState();
    // Always in front of the houses.
    this.renderer.clearDepth();
    this.renderer.render(this.scene, this.camera);
  }
}
